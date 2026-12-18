# Pump (Flutter app)

Android monitoring dashboard for the **Pump Anomaly Monitor** project. It listens to Cloud Firestore in real time and shows the pump status, score history, drift and alerts.

- Design and implementation: [`../docs/APP.md`](../docs/APP.md)
- Data model and security rules: [`../docs/FIRESTORE.md`](../docs/FIRESTORE.md)
- Setup (Firebase, `flutterfire configure`, running the app): [`../docs/SETUP.md`](../docs/SETUP.md)

Quick start:

```powershell
flutter pub get
flutterfire configure --project=<your-firebase-project-id> --platforms=android
flutter run --no-enable-impeller
```

The app shows data only while `bridge/bridge.py` is running (see the main [README](../README.md)).
