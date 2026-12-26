<h1 align="center">Pump Anomaly Monitor</h1>

<p align="center">
  Unsupervised anomaly detection for an industrial water pump (LSTM autoencoder),<br>
  with a real-time Flutter + Firebase monitoring dashboard.
</p>

<p align="center">
  <img alt="Python" src="https://img.shields.io/badge/Python-3776AB?logo=python&logoColor=white">
  <img alt="TensorFlow" src="https://img.shields.io/badge/TensorFlow-FF6F00?logo=tensorflow&logoColor=white">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white">
  <img alt="Firebase" src="https://img.shields.io/badge/Cloud%20Firestore-FFCA28?logo=firebase&logoColor=black">
  <img alt="Platform" src="https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white">
  <img alt="License" src="https://img.shields.io/badge/License-MIT-blue">
</p>


> **Note:** This project uses simulated live data. A Python script replays
> sensor readings from a public 2018 benchmark dataset.
> No physical pump is connected. Real-world deployment would require
> a separate sensor-to-cloud integration.

## Overview

The project has two parts that work together:

1. **A model that is measured honestly.** An LSTM autoencoder learns what a *normal* pump looks like and flags windows it cannot reconstruct. The first version of the project reported a precision of only 0.08 because of data leakage and an uncalibrated threshold, so the evaluation was rebuilt around block splits, cross-validation, bootstrap intervals, forward chaining and six comparison methods. See [`docs/MODEL.md`](docs/MODEL.md).
2. **A live monitoring system around it.** A Python *bridge* replays the data, scores every window with the model and writes the results to **Cloud Firestore**. A **Flutter app** listens to Firestore in real time and shows the pump status, score history, drift and alerts.

```mermaid
flowchart LR
    CSV[("sensor.csv<br/>220,320 readings<br/>51 sensors")] --> BR["bridge.py<br/>window → LSTM autoencoder<br/>→ score, status, drift"]
    BR -->|Firebase Admin SDK| FS[("Cloud Firestore")]
    FS -->|real-time streams| APP["Flutter app 'Pump'"]
    APP -.->|acknowledge alert| FS
```

## Screenshots

<details open>
<summary><b>☀️ Light theme</b></summary>

| Live · normal | Live · alarm | Insights · Score | Insights · Drift | Alerts |
|:--:|:--:|:--:|:--:|:--:|
| <img src="docs/screenshots/live-normal.jpeg" width="170" alt="Live screen, normal state"> | <img src="docs/screenshots/live-alarm.jpeg" width="170" alt="Live screen, alarm state"> | <img src="docs/screenshots/insights-score.jpeg" width="170" alt="Insights, score chart"> | <img src="docs/screenshots/insights-drift.jpeg" width="170" alt="Insights, drift view"> | <img src="docs/screenshots/alerts.jpeg" width="170" alt="Alerts screen"> |

</details>

<details>
<summary><b>🌙 Dark theme</b> (click to open)</summary>

| Live · normal | Live · no live data | Insights · Score | Insights · Drift | System |
|:--:|:--:|:--:|:--:|:--:|
| <img src="docs/screenshots/live-normal-dark.jpeg" width="170" alt="Live screen, normal state, dark theme"> | <img src="docs/screenshots/live-stale-dark.jpeg" width="170" alt="Live screen with stale data, dark theme"> | <img src="docs/screenshots/insights-score-dark.jpeg" width="170" alt="Insights, score chart, dark theme"> | <img src="docs/screenshots/insights-drift-dark.jpeg" width="170" alt="Insights, drift view, dark theme"> | <img src="docs/screenshots/system-dark.jpeg" width="170" alt="System screen, dark theme"> |

</details>

**[📸 Open the full gallery: every screen and state, light and dark →](docs/gallery/README.md)** · **[📄 Full documentation (PDF)](docs/Pump_Anomaly_Monitor_Documentation.pdf)**

[![Download APK](https://img.shields.io/badge/Download-APK-3DDC84?logo=android&logoColor=white)](https://github.com/Haram-Arshad/ML_Predictive_Maintenance_project/releases/latest)

**Demo video:** coming soon

## Features

### Model and bridge
- LSTM autoencoder trained on **normal windows only** (window of 30 readings, stride 3).
- **Label-free threshold** (99th percentile of normal validation errors), so no fault labels are needed to deploy it.
- **Alarm persistence rule:** `alarm` needs 3 of the last 5 windows above the threshold, which reduces single-window false alarms.
- **Explanations:** the three sensors with the largest reconstruction error for every window.
- **Drift monitor:** compares recent normal readings with the training reference, per sensor, in standard deviations.
- **Alert lifecycle:** opens on alarm, tracks the peak, closes after calm windows, flags *interrupted* alerts, and reuses the same alert when the same data is replayed (no duplicates).

### Mobile app (Android)
- **Live:** animated pump character whose mood follows the status, current error versus limit, top unusual sensors, shortcut to open alerts.
- **Stale-data awareness:** if the pump document is older than 20 seconds the app says **"No live data"** and shows the last known status instead of pretending the pump is live.
- **Insights:** *Score* (last 30/60/100 readings against the limit, with summary) and *Drift* (ring that shows the most drifted sensor, levels Stable / Watch / Drifting).
- **Alerts:** identical alerts grouped, states *Open / Interrupted / Closed*, filters, acknowledge one or all, and a detail page with the score chart around the alert.
- **System:** a live view of the pipeline (sensor data → bridge → Firestore → app) and which screen reads which data.
- Light and dark themes (remembered), animated splash, glass navigation bar, skeleton loaders, vibration when an alarm starts, accessibility labels and contrast-checked text colours.

## The model in brief

| | |
|---|---|
| Data | 220,320 readings, 51 sensors, `NORMAL` 205,836 · `RECOVERING` 14,477 · `BROKEN` 7 (about 6.6% abnormal) |
| Model | LSTM 128 → 64 → RepeatVector → LSTM 64 → 128 → Dense, trained on normal windows only |
| Score | mean absolute reconstruction error per window |
| Threshold | label-free: 99th percentile of normal validation errors (deployed value `0.05985`) |
| Evaluation | block split, 5-fold block cross-validation, bootstrap intervals, forward chaining, 6 comparison methods |

**Key findings** (details and all tables in [`docs/MODEL.md`](docs/MODEL.md)):

1. The LSTM **ranks abnormal windows well** (AUC about 0.98), but **other methods match it** (One-Class SVM, a GRU autoencoder, PCA, an LSTM + Isolation Forest hybrid).
2. **Threshold choice matters more than the model:** AUC stays near 0.99 across folds while F1 varies a lot. The label-free threshold performs about as well as the tuned one.
3. **Normal behaviour drifts** (one sensor moves by roughly 18 training standard deviations), which is why the app includes a drift monitor.
4. **Where the LSTM leads:** it alarms on more of the windows that contain a `BROKEN` reading than the Isolation Forest (42 of 70 vs 24 of 70 across all cross-validation folds), and its per-sensor error explains *which* sensors look unusual.

Primary test set snapshot:

| Method | AUC | AP | F1 (tuned) | F1 (label-free) |
|---|---|---|---|---|
| LSTM ensemble (3 seeds) | 0.982 | 0.726 | 0.789 | 0.783 |
| One-Class SVM | 0.983 | 0.733 | 0.760 | 0.799 |
| Isolation Forest | 0.942 | 0.491 | 0.547 | 0.554 |

Only six abnormal test blocks exist, so confidence intervals are wide (see `docs/MODEL.md`).

## Tech stack

| Layer | Technology |
|---|---|
| Model | Python, TensorFlow / Keras (LSTM autoencoder), scikit-learn, pandas, NumPy |
| Bridge | Python script, Firebase Admin SDK |
| Database | Cloud Firestore (Firebase, Spark plan, region `asia-south1`) |
| App | Flutter / Dart, Material 3, `firebase_core`, `cloud_firestore`, `fl_chart`, `shared_preferences` |
| Tooling | FlutterFire CLI, `flutter_launcher_icons`, `flutter_native_splash` |
| Font | [Inter](https://rsms.me/inter/) (SIL Open Font License) |

## Repository structure

```
notebooks/model_development.ipynb   full experiment with outputs (GPU, about 1.5 h on a Colab T4)
model_artifacts/                    lstm_autoencoder.keras, scaler.joblib, config.json
bridge/
  bridge.py                         replays data, scores windows, writes to Firestore
  check_model.py                    sanity check of the saved model
  requirements.txt                  pinned Python dependencies
data/                               sensor.csv (not committed, large)
flutter_app/                        Flutter app (package pump_monitor, display name "Pump")
  lib/{models,services,screens,widgets,theme}
docs/
  ARCHITECTURE.md                   system design, diagrams, design decisions
  MODEL.md                          model development and evaluation
  FIRESTORE.md                      data model, security rules, free-plan usage
  APP.md                            app design: screens, states, theme, accessibility
  SETUP.md                          step-by-step setup and troubleshooting
  screenshots/                      images used in this README
  diagrams/                         rendered diagrams (PNG) and their Mermaid sources (.mmd)
```

## Getting started

Full instructions, including Firebase setup and troubleshooting, are in [`docs/SETUP.md`](docs/SETUP.md). The short version (Windows PowerShell):

```powershell
# 0. Get the code
git clone https://github.com/Haram-Arshad/ML_Predictive_Maintenance_project.git
cd ML_Predictive_Maintenance_project

# 1. Bridge: Python environment
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r bridge/requirements.txt
#    put sensor.csv in data/ and the Firebase service account key OUTSIDE the repo:
#    ..\secrets\serviceAccountKey.json

python bridge/check_model.py                      # sanity check of the model
python bridge/bridge.py --dry-run                 # print only, nothing is written

# 2. App: connect your own Firebase project, then run on an Android phone
cd flutter_app
flutter pub get
flutterfire configure --project=<your-firebase-project-id> --platforms=android
flutter run --no-enable-impeller                  # flag only needed on devices that crash with Impeller

# 3. Start the replay (second terminal, from the repository root)
python bridge/bridge.py --rows 800 --delay 0.3
```

The alarm arrives after roughly 90 seconds with these options, then the status returns to normal.

## Firestore data model

| Path | Purpose |
|---|---|
| `pumps/pump-1` | current state: `status`, `score`, `threshold`, `dataTime`, `topSensors`, `replayRow`, `drift`, `updatedAt` |
| `pumps/pump-1/readings` | score history, one document per scored window |
| `alerts` | alert events: `startedAt`, `endedAt`, `peakScore`, `topSensors`, `acknowledged`, `interrupted` |

`dataTime`, `startedAt` and `endedAt` are the replayed 2018 sensor times; `updatedAt`, `writtenAt` and `createdAt` are real server times. Field list, example documents and rules: [`docs/FIRESTORE.md`](docs/FIRESTORE.md).

## Design decisions

- **Evaluation before features.** The model section spends more effort on *measuring* than on tuning (see [`docs/MODEL.md`](docs/MODEL.md)).
- **One listener per data source.** The app opens one stream on the pump document and shares it between screens; this keeps Firestore reads low on the free plan.
- **Honest UI.** A "DEMO · REPLAY" label, a stale-data state and an *Interrupted* alert state make sure the app never claims more than it knows.
- **Idempotent alerts.** Replaying the same event reuses its alert instead of creating a duplicate.
- **Simple state handling.** `StreamBuilder` and small stateful widgets, no state-management package.

More in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`docs/APP.md`](docs/APP.md).

## Testing and verification

- `bridge/check_model.py` loads the artifacts and scores one normal and one abnormal window.
- `bridge/bridge.py --dry-run` prints what would be written, without touching Firestore.
- The app was tested manually on an Android phone (Vivo V2212) in light and dark themes, including the stale-data, alarm and interrupted-alert cases.
- Automated unit and widget tests are not written yet (see the roadmap).

## Limitations

- **Simulation on historical data**, not a live deployment; one machine and one public dataset.
- Only **7 `BROKEN` readings** and about a dozen fault events: the system detects abnormal states in general and differences between methods should not be over-interpreted.
- **Drift is monitored, not solved**; a deployed system needs periodic retraining or recalibration.
- The **development Firestore rules allow public reads**. They must be locked down with authentication before the app is shared (see [`docs/FIRESTORE.md`](docs/FIRESTORE.md)).
- Firestore **Spark plan** limits apply (about 50,000 reads and 20,000 writes per day).
- The stale-data check uses the phone's clock, so the phone should use automatic date and time.
- The bridge runs on a laptop; there is no cloud scheduler. Tested on Android only.

## Roadmap

- [ ] Firebase Authentication and production security rules
- [ ] Unit tests for the data models and widget tests for the main screens; continuous integration
- [ ] Push notifications on alarm (Firebase Cloud Messaging; needs the Blaze plan for Cloud Functions)
- [ ] Rule-based "Ask Pump" assistant that answers from the live data
- [ ] Several pumps (the data model already uses one document per pump)
- [ ] Retraining / recalibration workflow for drift; try the Isolation Forest or the hybrid as the deployed model
- [ ] iOS build

## Security notes

- The Firebase **service account key must never be committed.** It is read from `../secrets/serviceAccountKey.json`, outside the repository.
- `google-services.json` and `firebase_options.dart` contain Firebase *client* identifiers, not secrets; access is controlled by the Firestore rules, which is why the rules matter.
- Make sure `.gitignore` covers `.venv/`, `secrets/`, `data/sensor.csv`, `flutter_app/android/local.properties` and build folders.

## License

Released under the [MIT License](LICENSE).

## Author

**Haram Arshad**

- GitHub: [github.com/Haram-Arshad](https://github.com/Haram-Arshad)
- Repository: [https://github.com/Haram-Arshad/ML_Predictive_Maintenance_project](https://github.com/Haram-Arshad/ML_Predictive_Maintenance_project)
- LinkedIn: [linkedin.com/in/haramarshad](https://www.linkedin.com/in/haramarshad)
- Email: [haramarshad484@gmail.com](mailto:haramarshad484@gmail.com)

Personal portfolio project, built end to end by the author (model, bridge, database and app).
