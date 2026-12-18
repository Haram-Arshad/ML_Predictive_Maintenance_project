# Firestore data model and security rules

Project: a Firebase project with Cloud Firestore (Native mode). The reference setup uses region `asia-south1` and the free **Spark** plan.

## 1. Collections at a glance

```
pumps/
  pump-1                      current state of the pump (one document per pump)
  pump-1/readings/{id}        score history (one document per scored window)
alerts/{id}                   alert events
```

## 2. `pumps/{pumpId}`

Written by the bridge on every scored window (`set` with `merge: true`).

| Field | Type | Description |
|---|---|---|
| `status` | string | `normal`, `warning` or `alarm` |
| `score` | number | reconstruction error of the latest window |
| `threshold` | number | deployed alarm threshold (`0.05985`) |
| `dataTime` | timestamp | **replayed** sensor time (2018) of the latest window |
| `topSensors` | array of `{sensor, error}` | the three sensors with the largest reconstruction error |
| `replayRow` | number | row of the CSV that was just replayed |
| `drift` | map, **optional** | `{ sensorsOver3Std: number, topSensors: [{sensor, std}] }`; missing until 300 normal readings were collected |
| `updatedAt` | timestamp | **real** server time of the write; the app uses it for "last update" and the stale check |

Example:

```json
{
  "status": "normal",
  "score": 0.0154,
  "threshold": 0.05985,
  "dataTime": "2018-04-12T11:26:00Z",
  "topSensors": [
    { "sensor": "sensor_18", "error": 0.059 },
    { "sensor": "sensor_49", "error": 0.044 },
    { "sensor": "sensor_17", "error": 0.040 }
  ],
  "replayRow": 17453,
  "drift": {
    "sensorsOver3Std": 0,
    "topSensors": [
      { "sensor": "sensor_01", "std": 2.15 },
      { "sensor": "sensor_49", "std": 2.10 },
      { "sensor": "sensor_37", "std": 1.71 }
    ]
  },
  "updatedAt": "2026-11-30T11:40:12Z"
}
```

## 3. `pumps/{pumpId}/readings/{id}`

One document per scored window (added by the bridge).

| Field | Type | Description |
|---|---|---|
| `dataTime` | timestamp | replayed sensor time (2018) |
| `score` | number | reconstruction error |
| `status` | string | status at that moment |
| `isAlarm` | boolean | `status == "alarm"` |
| `topSensors` | array | as above |
| `writtenAt` | timestamp | real server time; the app orders by this field |

The app shows the last 100 readings. Because several replays can store the same replay time, it keeps only the **current run** (it detects when `dataTime` jumps back).

## 4. `alerts/{id}`

| Field | Type | Description |
|---|---|---|
| `pumpId` | string | for example `pump-1` |
| `startedAt` | timestamp | replayed sensor time when the alarm started |
| `endedAt` | timestamp or `null` | `null` while the alert is open |
| `peakScore` | number | highest score of the alert (only updated when clearly higher, more than 5 percent) |
| `topSensors` | array | the most unusual sensors at the peak |
| `acknowledged` | boolean | set to `true` from the app |
| `interrupted` | boolean, optional | set by the bridge when the replay stopped while the alert was open |
| `createdAt` | timestamp | real server time of creation |

An alert is identified by `pumpId` + `startedAt`: replaying the same event reopens the existing document instead of creating another one.

## 5. Two kinds of time

| Fields | Meaning |
|---|---|
| `dataTime`, `startedAt`, `endedAt` | **replayed sensor time** from 2018. Shown as stored (UTC) and never treated as stale |
| `updatedAt`, `writtenAt`, `createdAt` | **real server time** (the actual date of the run) |

## 6. Indexes

No composite indexes are needed. The app queries `alerts` ordered by `startedAt`, `readings` ordered by `writtenAt`, and `readings` with a range on `dataTime`; the bridge uses equality filters only. All of these use Firestore's automatic single-field indexes.

## 7. Security rules

### Development rules (what the reference setup uses)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    match /pumps/{pumpId} {
      allow read: if true;
      match /readings/{readingId} {
        allow read: if true;
      }
    }

    match /alerts/{alertId} {
      allow read: if true;
      // the app may only change the "acknowledged" field
      allow update: if request.resource.data.diff(resource.data).affectedKeys()
                         .hasOnly(['acknowledged'])
                    && request.resource.data.acknowledged is bool;
    }
  }
}
```

> [!WARNING]
> `allow read: if true` lets **anyone who knows the project id** read the data. That is acceptable for replayed demo data, but not for anything real. Do not use these rules for a shared or production app.

The bridge uses the **Admin SDK**, which bypasses security rules, so it keeps working with any rules.

### Recommended rules once authentication is added

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() {
      return request.auth != null;
    }

    match /pumps/{pumpId} {
      allow read: if signedIn();
      match /readings/{readingId} {
        allow read: if signedIn();
      }
    }

    match /alerts/{alertId} {
      allow read: if signedIn();
      allow update: if signedIn()
                    && request.resource.data.diff(resource.data).affectedKeys()
                         .hasOnly(['acknowledged'])
                    && request.resource.data.acknowledged is bool;
    }
  }
}
```

To use them, add `firebase_auth` to the app and sign in (anonymous sign-in is the simplest start; a real user list needs email or Google sign-in plus per-user rules). Anonymous sign-in stops casual scraping but is not a strong access control.

## 8. Free-plan usage

| Item | Value |
|---|---|
| Spark plan daily quota | about 50,000 reads, 20,000 writes, 20,000 deletes, 1 GiB stored |
| Bridge, per scored window | 2 writes |
| Default 3,000-row replay | about 990 windows, so about 2,000 writes |
| App, per window and connected phone | about 2 reads |

If a quota is exceeded, Firestore rejects operations until the daily reset, and the app shows an error state. To reset demo data, delete the collections in the Firebase console, or remove duplicate alerts with `python bridge/bridge.py --dedupe-alerts`.

## 9. Service account key

The bridge authenticates with a service account key (Firebase console → Project settings → Service accounts → Generate new private key). Keep the file **outside the repository** (the code expects `../secrets/serviceAccountKey.json`, or pass `--key`). Never paste it into chats or commit it. If it leaks, delete the key in the Google Cloud console and generate a new one.
