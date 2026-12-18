# Setup guide

Complete instructions to run the whole system on your own machine and Firebase project. Commands are for **Windows PowerShell**; on macOS or Linux use the equivalent shell commands.

## 1. What you need

| Tool | Notes |
|---|---|
| Python | a version supported by TensorFlow 2.21 (see tensorflow.org/install) |
| Flutter SDK | recent stable (the project uses Dart `^3.9.2`) |
| Android phone with USB debugging, or an emulator | the app is tested on Android only |
| Node.js | only to install the Firebase CLI |
| Firebase CLI and FlutterFire CLI | `npm install -g firebase-tools` and `dart pub global activate flutterfire_cli` |
| A Google account | for the Firebase project |
| The dataset `sensor.csv` | public benchmark; see the link in [`MODEL.md`](MODEL.md#dataset) |

## 2. Get the code

```powershell
git clone https://github.com/Haram-Arshad/ML_Predictive_Maintenance_project.git
cd ML_Predictive_Maintenance_project
```

## 3. Create the Firebase project

1. Open the [Firebase console](https://console.firebase.google.com) and create a project.
2. **Build → Firestore Database → Create database** (production mode is fine; choose a region close to you).
3. **Rules tab:** paste the development rules from [`FIRESTORE.md`](FIRESTORE.md#7-security-rules) and click **Publish**.
4. **Project settings → Service accounts → Generate new private key.** Save the downloaded file **outside the repository**, for example as `..\secrets\serviceAccountKey.json` (next to the repository folder). Never commit or share this file.

## 4. Set up the bridge (Python)

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r bridge/requirements.txt
```

If PowerShell blocks the activation script, run `Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned` first.

Put the dataset at `data/sensor.csv`, and make sure `model_artifacts/` contains `lstm_autoencoder.keras`, `scaler.joblib` and `config.json`.

Check the model:

```powershell
python bridge/check_model.py
```

It prints the window length, the number of sensors and the threshold, then scores one normal and one abnormal window (the abnormal one should say `ALARM`).

Try the bridge without writing anything:

```powershell
python bridge/bridge.py --dry-run
```

## 5. Set up the app (Flutter)

```powershell
cd flutter_app
firebase login
flutterfire configure --project=<your-firebase-project-id> --platforms=android
flutter pub get
```

`flutterfire configure` registers the Android app and generates `lib/firebase_options.dart` for **your** project. Connect the phone and run:

```powershell
flutter run --no-enable-impeller
```

(The flag is only needed on devices that crash with the Impeller renderer; the manifest already disables Impeller.)

If the project is on a different drive than your Pub cache, add `kotlin.incremental=false` to `flutter_app/android/gradle.properties` (see the troubleshooting table).

## 6. Start the replay

Open a **second terminal** at the repository root, activate the virtual environment, then:

```powershell
python bridge/bridge.py --rows 800 --delay 0.3
```

| Option | Meaning |
|---|---|
| `--rows` | number of readings to replay (default 3000) |
| `--delay` | seconds between scored windows (default 0.5); larger is gentler on the free plan |
| `--start` | first row (default: 700 rows before the first fault, so the replay goes normal → alarm → normal) |
| `--every` | score every N readings (default: the stride in `config.json`) |
| `--calm` | calm windows before an alert is closed (default 3) |
| `--pump-id` | pump document id (default `pump-1`) |
| `--key` | path of the service account key |
| `--dry-run` | print only, write nothing |
| `--dedupe-alerts` | delete duplicate alerts (same start time), then exit |

Stop with `Ctrl + C`. If an alert is open at that moment it is flagged *interrupted*.

**A good demo run:** `--rows 800 --delay 0.3` reaches the alarm in about 90 seconds. Stop the bridge afterwards to show the "No live data" state.

## 7. Optional: icon and splash

```powershell
cd flutter_app
dart run flutter_launcher_icons        # launcher icon from assets/icon
dart run flutter_native_splash:create  # native splash from assets/splash
```

## 8. Taking screenshots

Use these file names in `docs/screenshots/` (the README expects them):

| File | Screen |
|---|---|
| `live-normal.png` | Live, status normal |
| `live-alarm.png` | Live, alarm |
| `insights-score.png` | Insights → Score |
| `insights-drift.png` | Insights → Drift |
| `alerts.png` | Alerts |

Tips: use `--delay 0.3` so the alarm shows up quickly; switch themes with the sun/moon button in the header; use your phone's scroll (long) screenshot for tall pages; keep the images around 600 to 1000 px wide.

## 9. Troubleshooting

| Problem | Cause and fix |
|---|---|
| The app crashes at start on some phones | Impeller renderer. Keep the manifest meta-data `io.flutter.embedding.android.EnableImpeller` = `false` and run with `--no-enable-impeller` |
| Gradle: "this and base files have different roots" (Kotlin cache) | project and Pub cache are on different drives. Add `kotlin.incremental=false` to `flutter_app/android/gradle.properties`, run `flutter clean`, rebuild |
| App shows "Permission denied" | Firestore rules were not published or do not allow reads. Re-check section 3 |
| App shows "No data yet" | `pumps/pump-1` does not exist. Run the bridge |
| App shows "No live data" | the last update is older than 20 s: the bridge is not running, or the phone clock is wrong (turn on automatic date and time) |
| `Service account key not found` | the key is not at `..\secrets\serviceAccountKey.json`; pass `--key <path>` |
| `InconsistentVersionWarning` for `MinMaxScaler` | the scaler was saved with scikit-learn 1.6.1 but 1.9.1 is installed. Pin `scikit-learn==1.6.1` or re-save the scaler; see [`MODEL.md`](MODEL.md#known-issues) |
| `UserWarning: Detected filter using positional arguments` | harmless warning from the Firestore client; the bridge works normally |
| Several identical alerts (`×4`) | created by older bridge versions. Run `python bridge/bridge.py --dedupe-alerts` once |
| Firestore quota exceeded | free-plan daily limit reached (about 20,000 writes or 50,000 reads). Wait for the reset or use fewer rows and a larger `--delay` |
| `pubspec.yaml` error "Mapping values are not allowed here" | indentation: `fonts:` and similar keys must align with `uses-material-design:` (two spaces), top-level keys such as `flutter_native_splash:` start at column 0 |
| The score chart looks mixed up after replaying | it shows only the current run; if you want a clean history, delete the `readings` collection in the console |

## 10. Repository hygiene checklist

Before publishing the repository:

- [ ] no service account key or other secret anywhere (search the history too)
- [ ] `.gitignore` covers `.venv/`, `secrets/`, `data/sensor.csv`, `flutter_app/android/local.properties`, `build/` and `.dart_tool/`
- [ ] model artifacts are small enough for GitHub (files over 100 MB are rejected; use Git LFS or a release asset if needed)
- [ ] the dataset link and screenshots are filled in the README 
- [ ] the Firestore rules are the ones you intend to publish (see the warning in [`FIRESTORE.md`](FIRESTORE.md))
