# Architecture

This document explains how the parts of **Pump Anomaly Monitor** fit together and why they are built this way.

> **Scope reminder:** the data is a replay of a public benchmark from 2018. The architecture is realistic for a monitoring system, but no physical pump is connected.

## 1. Components

| Component | Runs on | Responsibility |
|---|---|---|
| `bridge/bridge.py` | a laptop (Python) | Replays the sensor data, scores windows with the saved model, computes status, drift and alerts, writes to Firestore |
| `model_artifacts/` | next to the bridge | LSTM autoencoder, scaler and `config.json` (threshold, alarm rule, reference statistics) |
| Cloud Firestore | Firebase (region `asia-south1`, Spark plan) | Stores the live state, the score history and the alerts; pushes changes to listeners |
| Flutter app "Pump" | Android phone | Listens to Firestore in real time and shows status, history, drift and alerts; writes only `acknowledged` on an alert |

## 2. Data flow

```mermaid
flowchart LR
    subgraph Laptop
        CSV[("sensor.csv")] --> BR["bridge.py"]
        ART[("model_artifacts<br/>model + scaler + config")] --> BR
    end
    BR -->|"Admin SDK<br/>(service account key)"| FS[("Cloud Firestore")]
    FS -->|"snapshot streams"| APP["Flutter app"]
    APP -.->|"update: acknowledged = true"| FS
```

The bridge is the only writer of pump data. The app is a read-mostly client: its single write is acknowledging an alert, and the security rules limit that update to the `acknowledged` field.

## 3. One scoring cycle

```mermaid
sequenceDiagram
    participant B as bridge.py
    participant M as LSTM autoencoder
    participant F as Cloud Firestore
    participant A as Flutter app

    loop every scored window (every 3 readings)
        B->>M: scaled window (30 readings x 51 sensors)
        M-->>B: reconstruction
        B->>B: score, top 3 sensors, status (3 of last 5), drift
        B->>F: set pumps/pump-1 (merge)
        B->>F: add pumps/pump-1/readings
        opt status is alarm and no alert is open
            B->>F: open alert (reuse the alert of the same event if it exists)
        end
    end
    F-->>A: snapshot of pumps/pump-1
    A->>A: stale check (older than 20 s?) and UI update
    A->>F: update alerts/{id}.acknowledged (on tap)
```

Per scored window the bridge performs **two writes** (the pump document and one reading), plus an occasional alert write.

## 4. Status rule

The bridge keeps the outcome of the last 5 windows (`score > threshold`). The deployed threshold is `0.05985`.

| Condition | Status |
|---|---|
| at least 3 of the last 5 windows above the threshold | `alarm` |
| the latest window above the threshold, but fewer than 3 of 5 | `warning` |
| otherwise | `normal` |

The persistence rule (`k = 3`, `m = 5`) is stored in `config.json`. It trades a little detection delay for fewer single-window false alarms.

## 5. Alert lifecycle

```mermaid
stateDiagram-v2
    [*] --> Open: status becomes alarm
    Open --> Open: clearly higher peak (more than 5 percent) updates peakScore
    Open --> Closed: 3 calm windows, endedAt is set
    Open --> Interrupted: replay stopped while open (interrupted = true)
    Interrupted --> Open: same event replayed again (alert is reused)
    Closed --> [*]
    Interrupted --> [*]
```

- **Acknowledged** is independent of the lifecycle: any alert can be acknowledged from the app.
- **No duplicates:** the bridge first looks for an alert of the same pump with the same `startedAt`. If one exists, it is reopened and reused. `python bridge/bridge.py --dedupe-alerts` removes duplicates that were created by earlier versions.
- **Leftovers:** at start-up the bridge flags alerts that were left open by a stopped run as `interrupted`.
- **Grouping in the app:** alerts with the same pump, start time and peak are shown as one card (`×N`) with a breakdown such as "4 identical alerts: 1 open, 3 interrupted".

## 6. Drift monitor

The model was trained on normal data from the past, but the normal behaviour of this pump moves over time (see [`MODEL.md`](MODEL.md)). The bridge therefore:

1. keeps the last 300 readings that were **not** taken during an alarm,
2. averages them per sensor,
3. compares each mean with the training reference (`reference_statistics` in `config.json`) in training standard deviations,
4. writes `drift.sensorsOver3Std` and the three most drifted sensors to the pump document.

The app turns this into three levels: **Stable** (below 2 std), **Watch** (2 std or more) and **Drifting** (3 std or more, or any sensor above 3).

## 7. Data freshness in the app

Firestore only delivers a snapshot when something changes, so a stopped bridge looks like "nothing new". The app therefore compares the server timestamp `updatedAt` with the phone clock:

- age up to **20 seconds** → live;
- older → **stale**: the mascot sleeps, the title says "No live data", the last known status is shown as a label, and an amber banner explains that the bridge is not running.

This depends on the phone clock being correct (automatic date and time).

## 8. Reads, writes and the free plan

| Action | Firestore usage |
|---|---|
| bridge, per scored window | 2 writes |
| a 3,000-row replay (default `--rows`) | about 990 windows, so about 2,000 writes |
| app, per scored window and connected phone | about 2 reads (pump document + new reading) |
| app start | up to 100 reads for the last readings, plus alerts |

The Spark plan allows roughly 50,000 reads and 20,000 writes per day, so a handful of replays per day is fine, but a long replay with a tiny `--delay` should not be left running unattended.

To keep reads low the app opens **one** listener on `pumps/pump-1` (shared by Live, Insights, Alerts and System) and one on the alerts query (shared by the tab badge and the Alerts screen). Screens are kept alive with an `IndexedStack`, so switching tabs does not re-subscribe.

## 9. Design decisions and trade-offs

| Decision | Reason | Trade-off |
|---|---|---|
| Firestore as the only interface between bridge and app | real-time streams without writing a server; works offline-first on the phone | free-plan quotas; polling-free but every update costs reads |
| Python bridge instead of Cloud Functions | the model needs TensorFlow; Cloud Functions need the paid Blaze plan | the bridge must run on a laptop |
| Label-free threshold | deployment has no fault labels | assumes a healthy calibration period exists |
| 3-of-5 alarm persistence | fewer single-window false alarms | slightly later alarms |
| Alerts keyed by event start time | makes replays idempotent | in a real deployment, identity would come from a real event id |
| `StreamBuilder`, no state-management package | the state is a few streams; less code to maintain | would need rethinking for many pumps |
| Replayed 2018 timestamps shown as stored (UTC) | honest about the data; no timezone shift | differs from the phone's local time on purpose |

## 10. Failure modes

| What happens | Result |
|---|---|
| Bridge stops | app turns stale after 20 s; an open alert becomes *interrupted* |
| Replay restarted | the score chart detects the time jump and shows only the current run; the alert of the same event is reused |
| Phone offline | Firestore serves cached data; the stale check eventually shows "No live data" |
| Rules deny access | the app shows a dedicated "Permission denied" message |
| Missing fields (for example `drift`) | all parsing is defensive; the UI shows a friendly empty state |

## 11. Extending the system

- **Several pumps:** the data model has one document per pump (`pumps/{id}`); the bridge already takes `--pump-id`. The app would need a pump list and a selected-pump state.
- **Real sensors:** replace the CSV replay with a data source that delivers windows (MQTT, HTTP or a gateway); the scoring and Firestore parts stay the same.
- **Authentication:** add Firebase Authentication in the app and tighten the rules (see [`FIRESTORE.md`](FIRESTORE.md)).
- **Notifications:** Firebase Cloud Messaging triggered when `status` becomes `alarm`; this needs a server component (Blaze plan) or an always-on bridge that sends the message itself.
