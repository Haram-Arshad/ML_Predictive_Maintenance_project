"""Sanity check: load the saved model artifacts and score two example windows.

Run from the project root with the virtual environment active:
    python bridge/check_model.py
"""
import json
import time
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import tensorflow as tf

ROOT = Path(__file__).resolve().parent.parent
ARTIFACTS = ROOT / "model_artifacts"
DATA = ROOT / "data" / "sensor.csv"

# 1. Load the artifacts saved by the notebook
config = json.loads((ARTIFACTS / "config.json").read_text())
scaler = joblib.load(ARTIFACTS / "scaler.joblib")
model = tf.keras.models.load_model(ARTIFACTS / "lstm_autoencoder.keras")

W = config["window_length"]
sensors = config["sensor_columns"]
threshold = config["threshold"]
print(f"Model loaded | window length: {W} | sensors: {len(sensors)} | threshold: {threshold:.4f}")

# 2. Load the data with the same cleaning as in the notebook
df = pd.read_csv(DATA)
df["timestamp"] = pd.to_datetime(df["timestamp"])
df = df.sort_values("timestamp").ffill().bfill().reset_index(drop=True)
abnormal = (df["machine_status"] != "NORMAL").astype(int).to_numpy()


def reconstruction_error(start):
    """Scale one window of W readings and return its reconstruction error."""
    values = df.loc[start:start + W - 1, sensors].to_numpy()
    window = scaler.transform(values).astype("float32")[np.newaxis]
    rebuilt = model.predict(window, verbose=0)
    return float(np.mean(np.abs(rebuilt - window)))


# 3. Pick one fully normal and one fully abnormal window
window_sum = np.convolve(abnormal, np.ones(W, dtype=int), mode="valid")
normal_starts = np.where(window_sum == 0)[0]
abnormal_starts = np.where(window_sum == W)[0]
examples = {
    "normal": int(normal_starts[min(5000, len(normal_starts) - 1)]),
    "abnormal": int(abnormal_starts[len(abnormal_starts) // 2]),
}

# 4. Score them
for name, start in examples.items():
    t0 = time.time()
    error = reconstruction_error(start)
    verdict = "ALARM" if error > threshold else "ok"
    print(f"{name:9s} window (rows {start}-{start + W - 1}): error = {error:.4f} -> {verdict} "
          f"({(time.time() - t0) * 1000:.0f} ms)")
