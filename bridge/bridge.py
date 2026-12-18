"""Bridge: replays the sensor data as a live stream, scores it with the saved model
and writes the results to Firestore (or only prints them with --dry-run).

Run from the project root with the virtual environment active, for example:
    python bridge/bridge.py --dry-run                 # print only, nothing is written
    python bridge/bridge.py --rows 1500 --delay 1     # write to Firestore
    python bridge/bridge.py --dedupe-alerts           # remove duplicate alerts, then exit
"""
import argparse
import json
import time
from collections import deque
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import tensorflow as tf

ROOT = Path(__file__).resolve().parent.parent
ARTIFACTS = ROOT / "model_artifacts"
DATA = ROOT / "data" / "sensor.csv"
DEFAULT_KEY = ROOT.parent / "secrets" / "serviceAccountKey.json"   # kept outside the repository
DRIFT_WINDOW = 300      # number of recent readings used by the drift monitor


# ----------------------------------------------------------------------------- sinks
class DryRunSink:
    """Prints what would be written. Nothing leaves the computer."""

    def __init__(self):
        self.writes = 0

    def set_pump(self, pump_id, data):
        self.writes += 1
        if self.writes == 1:
            print(f"[dry-run] pumps/{pump_id} (first document):")
            print(json.dumps(data, indent=2, default=str))

    def add_reading(self, pump_id, data):
        self.writes += 1

    def create_alert(self, data):
        self.writes += 1
        print("[dry-run] NEW ALERT:", json.dumps(data, default=str))
        return f"dry-run-alert-{self.writes}"

    def open_alert(self, pump_id, started_at, data):
        return self.create_alert({"pumpId": pump_id, "startedAt": started_at, **data})

    def update_alert(self, alert_id, data):
        self.writes += 1
        print(f"[dry-run] update {alert_id}:", json.dumps(data, default=str))

    def mark_leftover_alerts(self, pump_id):
        return 0

    def dedupe_alerts(self, pump_id):
        return 0


class FirestoreSink:
    """Writes to Firestore. `db` is a firestore client; `server_ts` is firestore.SERVER_TIMESTAMP."""

    def __init__(self, db, server_ts):
        self.db, self.ts, self.writes = db, server_ts, 0

    def set_pump(self, pump_id, data):
        self.db.collection("pumps").document(pump_id).set({**data, "updatedAt": self.ts}, merge=True)
        self.writes += 1

    def add_reading(self, pump_id, data):
        self.db.collection("pumps").document(pump_id).collection("readings").add({**data, "writtenAt": self.ts})
        self.writes += 1

    def create_alert(self, data):
        _, ref = self.db.collection("alerts").add({**data, "createdAt": self.ts})
        self.writes += 1
        return ref.id

    def open_alert(self, pump_id, started_at, data):
        """Open an alert. If the same event already exists (same start time, e.g. the
        same data replayed again), reuse that document instead of creating a duplicate."""
        query = (self.db.collection("alerts")
                 .where("pumpId", "==", pump_id)
                 .where("startedAt", "==", started_at)
                 .limit(1))
        for doc in query.stream():
            doc.reference.update({**data, "interrupted": False})
            self.writes += 1
            return doc.id
        return self.create_alert({"pumpId": pump_id, "startedAt": started_at, **data})

    def update_alert(self, alert_id, data):
        self.db.collection("alerts").document(alert_id).update(data)
        self.writes += 1

    def mark_leftover_alerts(self, pump_id):
        """A previous run was stopped while an alert was open: flag those alerts."""
        query = (self.db.collection("alerts")
                 .where("pumpId", "==", pump_id)
                 .where("endedAt", "==", None))
        n = 0
        for doc in query.stream():
            if not doc.to_dict().get("interrupted"):
                doc.reference.update({"interrupted": True})
                n += 1
        self.writes += n
        return n

    def dedupe_alerts(self, pump_id):
        """Delete duplicate alerts (same start time) and keep the oldest of each."""
        groups = {}
        for doc in self.db.collection("alerts").where("pumpId", "==", pump_id).stream():
            d = doc.to_dict()
            groups.setdefault(d.get("startedAt"), []).append((d.get("createdAt"), doc))
        removed = 0
        for items in groups.values():
            if len(items) < 2:
                continue
            items.sort(key=lambda t: (t[0] is None, t[0]))
            for _, doc in items[1:]:
                doc.reference.delete()
                removed += 1
        self.writes += removed
        return removed


def make_firestore_sink(key_path):
    import firebase_admin
    from firebase_admin import credentials, firestore

    if not Path(key_path).exists():
        raise SystemExit(f"Service account key not found: {key_path}\n"
                         "Download it from Firebase console > Project settings > Service accounts.")
    firebase_admin.initialize_app(credentials.Certificate(str(key_path)))
    return FirestoreSink(firestore.client(), firestore.SERVER_TIMESTAMP)


# ----------------------------------------------------------------------------- helpers
def load_artifacts():
    config = json.loads((ARTIFACTS / "config.json").read_text())
    scaler = joblib.load(ARTIFACTS / "scaler.joblib")
    model = tf.keras.models.load_model(ARTIFACTS / "lstm_autoencoder.keras")
    return config, scaler, model


def load_stream():
    df = pd.read_csv(DATA)
    df["timestamp"] = pd.to_datetime(df["timestamp"])
    return df.sort_values("timestamp").ffill().bfill().reset_index(drop=True)


def drift_summary(buffer, ref_mean, ref_std, sensors):
    """How far the recent normal-looking readings have moved from the training reference (in std)."""
    z = np.abs(np.mean(buffer, axis=0) - ref_mean) / (ref_std + 1e-9)
    top = np.argsort(z)[::-1][:3]
    return {"sensorsOver3Std": int((z > 3).sum()),
            "topSensors": [{"sensor": sensors[i], "std": round(float(z[i]), 2)} for i in top]}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pump-id", default="pump-1")
    ap.add_argument("--start", type=int, default=None,
                    help="first row of the replay (default: 700 rows before the first fault, so that the replay "
                         "shows normal -> alarm -> normal)")
    ap.add_argument("--rows", type=int, default=3000, help="number of readings to replay")
    ap.add_argument("--every", type=int, default=None, help="score every N readings (default: stride from config)")
    ap.add_argument("--delay", type=float, default=0.5, help="seconds between scored windows")
    ap.add_argument("--print-every", type=int, default=20, help="print a progress line every N windows (and at every status change)")
    ap.add_argument("--calm", type=int, default=3, help="calm ticks before an alert is closed")
    ap.add_argument("--key", default=str(DEFAULT_KEY), help="path of the service account key")
    ap.add_argument("--dry-run", action="store_true", help="print only, do not write to Firestore")
    ap.add_argument("--dedupe-alerts", action="store_true",
                    help="delete duplicate alerts (same start time), keep one of each, then exit")
    args = ap.parse_args()

    if args.dedupe_alerts:
        sink = DryRunSink() if args.dry_run else make_firestore_sink(args.key)
        print(f"Removed {sink.dedupe_alerts(args.pump_id)} duplicate alert(s).")
        return

    config, scaler, model = load_artifacts()
    W, sensors, threshold = config["window_length"], config["sensor_columns"], config["threshold"]
    every = args.every or config.get("stride", 3)
    k, m = config.get("persistence", {}).get("k", 1), config.get("persistence", {}).get("m", 1)
    ref = config.get("reference_statistics")
    ref_mean = np.array(ref["sensor_mean"]) if ref else None
    ref_std = np.array(ref["sensor_std"]) if ref else None

    df = load_stream()
    raw = df[sensors].to_numpy()
    times = df["timestamp"]
    if args.start is None:
        first_fault = int(np.argmax((df["machine_status"] != "NORMAL").to_numpy()))
        args.start = max(0, first_fault - 700)
    end = min(args.start + args.rows, len(df))
    n_windows = max(0, (end - args.start - W) // every + 1)
    print(f"Replaying rows {args.start}-{end - 1}: {n_windows} windows | threshold {threshold:.4f} "
          f"| alarm rule: {k} of the last {m} windows")

    if ref_mean is not None:   # sanity check of the drift reference on early readings
        early = raw[:1000]
        z0 = np.median(np.abs(early.mean(axis=0) - ref_mean) / (ref_std + 1e-9))
        print(f"Drift reference check: median shift on early data = {z0:.2f} std (should be below 1)")

    sink = DryRunSink() if args.dry_run else make_firestore_sink(args.key)
    if not args.dry_run:
        print(f"Estimated writes: about {2 * n_windows} (Firestore free plan: check the Usage tab for daily limits)")

    # alerts left open by an earlier run that was stopped: flag them, so the app shows them as interrupted
    leftover = sink.mark_leftover_alerts(args.pump_id)
    if leftover:
        print(f"Marked {leftover} leftover open alert(s) from an earlier run as interrupted.")

    buffer, drift_buf, recent = deque(maxlen=W), deque(maxlen=DRIFT_WINDOW), deque(maxlen=m)
    open_alert, peak, calm, counts = None, 0.0, 0, {"normal": 0, "warning": 0, "alarm": 0}
    last_status, n_ticks = None, 0

    try:
        for n_read, i in enumerate(range(args.start, end)):
            buffer.append(raw[i])
            if last_status != "alarm":          # drift is measured on normal-state readings only
                drift_buf.append(raw[i])
            if len(buffer) < W or (n_read - (W - 1)) % every != 0:
                continue

            window = scaler.transform(np.array(buffer)).astype("float32")[np.newaxis]
            errors = np.abs(model.predict(window, verbose=0) - window)[0]      # shape (W, sensors)
            score = float(errors.mean())
            sensor_err = errors.mean(axis=0)
            top = [{"sensor": sensors[j], "error": round(float(sensor_err[j]), 4)}
                   for j in np.argsort(sensor_err)[::-1][:3]]

            recent.append(score > threshold)
            status = "alarm" if sum(recent) >= k else ("warning" if recent[-1] else "normal")
            counts[status] += 1
            data_time = times[i].to_pydatetime()

            pump = {"status": status, "score": round(score, 5), "threshold": round(float(threshold), 5),
                    "dataTime": data_time, "topSensors": top, "replayRow": int(i)}
            if ref_mean is not None and len(drift_buf) == DRIFT_WINDOW:
                pump["drift"] = drift_summary(drift_buf, ref_mean, ref_std, sensors)
            sink.set_pump(args.pump_id, pump)
            sink.add_reading(args.pump_id, {"dataTime": data_time, "score": round(score, 5),
                                            "status": status, "isAlarm": status == "alarm", "topSensors": top})

            # alert handling: open on alarm, keep the peak, close after a few calm windows
            if status == "alarm":
                calm = 0
                if open_alert is None:
                    peak = score
                    # reuses an existing alert of the same event (same start time) instead of duplicating it
                    open_alert = sink.open_alert(args.pump_id, data_time,
                                                 {"endedAt": None, "peakScore": round(score, 5),
                                                  "topSensors": top, "acknowledged": False})
                elif score > peak * 1.05:      # only a clearly higher peak is written (saves writes)
                    peak = score
                    sink.update_alert(open_alert, {"peakScore": round(score, 5), "topSensors": top})
            elif open_alert is not None:
                calm += 1
                if calm >= args.calm:
                    sink.update_alert(open_alert, {"endedAt": data_time})
                    open_alert = None

            n_ticks += 1
            if status != last_status or n_ticks % args.print_every == 0:
                extra = f" | drift: {pump['drift']['sensorsOver3Std']} sensors > 3 std" if "drift" in pump else ""
                print(f"row {i:6d} | {status:7s} | error {score:.4f} | top sensor {top[0]['sensor']}{extra}")
            last_status = status
            if not args.dry_run:
                time.sleep(args.delay)
    except KeyboardInterrupt:
        print("\nStopped by user.")

    if open_alert is not None:
        # the replay stopped while an alert was still open: flag it so the app shows it as interrupted
        sink.update_alert(open_alert, {"interrupted": True})

    print(f"\nDone. Windows by status: {counts} | writes: {sink.writes}")


if __name__ == "__main__":
    main()