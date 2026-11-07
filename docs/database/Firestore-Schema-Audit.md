# Irrigauge Firestore schema audit

Prepared 1 November 2026 from the application source and four user-supplied Firebase Console screenshots. This is an as-implemented model, not a proposed redesign or exhaustive database export. Screenshots confirm selected documents; they cannot establish the fields or completeness of every document in the database. No database changes were made.

## Deliverables and notation

- `Irrigauge-Firestore-ERD.drawio`: editable entity boxes and native crow's-foot connectors.
- `Irrigauge-Firestore-ERD.svg`: portable diagram preview.
- PK: document identity within its collection. PK*: components of the full history-record identity. These are path values, not additional stored fields.
- The ERD uses `int` for numeric fields as specified by the database owner. Firestore integers are signed 64-bit values; the screenshot explicitly shows int64 for `sensor3_moisture`. This labeling is not an exhaustive type audit of all stored documents. The application also accepts broader numeric types in several readers, as described below.
- Dashed connectors are non-identifying shared-key associations. The solid history connector identifies a record through its parent path. These are not enforced SQL foreign keys.

## Stored document types

| Entity | Actual path | Stored body fields | Evidence |
|---|---|---|---|
| USER_PROFILE | `users/{uid}` | `createdAt`, `lastSignIn`, optional `email`, `name`, `photoUrl`, `phoneNumber` | Screenshot confirms first three; optional additional fields come from AuthService |
| SENSOR_SNAPSHOT | `sensors/{deviceId}` | `sensor1_moisture`, `sensor2_moisture`, `sensor3_moisture`, `humidity`, `Temperature`, `pump1_active`, `pump2_active`, `pump3_active`, `timestamp` | All visible in sensor screenshot; app reads all except stored timestamp |
| IRRIGATION_SETTINGS | `thresholds/{deviceId}` | `thresholdPercentage`, `duration`, `irrigationMode` | Screenshot and read/write code |
| HISTORY_PARENT | `history/{deviceId}` | `averageHumidity`, `averageMoisture`, `averageTemperature`, `historyTimeStamp`, `pumpStatus` | Visible in history-parent screenshot; no parent-field reader/writer found in the app |
| HISTORY_RECORD | `history/{deviceId}/records/{recordId}` | `averageMoisture`, `averageHumidity`, `averageTemperature`, `historyTimeStamp`, `pumpStatus` | Subcollection visible; record field schema derived from HistoryProvider, not a screenshot of a record |

`recordId` is described by code as the window-start UTC epoch seconds represented as a document ID. `deviceId` plus `recordId` identifies a record globally in this modeled path. The reader does not validate that an arbitrary record ID conforms to that convention.

## Relationships and cardinalities

1. SENSOR_SNAPSHOT ↔ IRRIGATION_SETTINGS: **0..1 to 0..1**, matched by equal document IDs. Each collection has at most one document with a given ID; counterpart existence is not enforced by the inspected code. The screenshot shows both for `IRR-12345`.
2. SENSOR_SNAPSHOT ↔ HISTORY_PARENT: **0..1 to 0..1**, matched by equal document IDs. These are peer documents in different collections. History is not nested beneath sensors.
3. HISTORY_PARENT ↔ HISTORY_RECORD: **0..1 populated parent document to 0..N records**. Every record has exactly one parent *path*, but that path need not contain an existing parent document. The solid identifying connector refers to the path component in the record key, not an enforced parent-existence constraint. This distinction is why the diagram uses optionality at the stored-parent end.
4. USER_PROFILE: intentionally disconnected from device data. `uid` matches a Firebase Authentication UID during profile creation, but Firebase Authentication is an external identity service, not another Firestore collection. No `userId`, `ownerId`, user-device join collection, or user-scoped device subcollection was found in the inspected code or screenshots.

Settings and history also share the same device identifier transitively. This is not an extra ownership relationship. A sensor snapshot contains three sensor-channel fields and three pump-state fields; separate SENSOR, PUMP, or GATEWAY collections would invent a schema that is not evidenced here.

Firestore permits subcollection documents without an existing parent document and does not automatically remove subcollections when a parent document is deleted. See [Firebase's data model](https://firebase.google.com/docs/firestore/data-model) and [deleting data](https://firebase.google.com/docs/firestore/manage-data/delete-data). Do not interpret the ERD as a cascade-delete specification.

## Program trace

| Operation | Source location | Behavior |
|---|---|---|
| Profile creation/update | `lib/services/auth_service.dart:195` | Reads `users/{auth.uid}`. Creates timestamps and available identity fields if absent; otherwise updates only `lastSignIn`. Failure is logged without blocking authentication. |
| Device validation | `lib/widgets/connection_screen.dart:190` | Server-only read of `sensors/{deviceId}`; checks document existence. This is not an ownership check. Actual permissions depend on deployed security rules. |
| Device selection | `lib/providers/connection_service.dart:33` | Loads/saves selected device ID and connection method in SharedPreferences. Does not persist a Firestore user-device association. |
| Live telemetry | `lib/providers/sensor_provider.dart:204` | Subscribes to `sensors/{deviceId}`; parses moisture, humidity, temperature, and three actual pump states. |
| Settings reads | `lib/providers/threshold_provider.dart:333` | Subscribes to `thresholds/{deviceId}` and updates local settings. |
| Settings writes | `lib/providers/threshold_provider.dart:450` | Remote mode merges three settings fields into `thresholds/{deviceId}`. Bluetooth mode sends a gateway command instead. |
| Recent history | `lib/providers/history_provider.dart:433` | Reads `history/{deviceId}/records`, filters on `historyTimeStamp` and orders by the same field. |
| Older history | `lib/providers/history_provider.dart:505` | Queries record timestamp ranges and caches results in app memory. |
| Parent history data | Screenshot `001838` | Existing stored fields confirmed, but no app reader/writer found for them. Their writer, purpose, and update policy remain unverified. |

## Field semantics and discrepancies

- **History parent versus records:** parent summary values are not what the app charts. The app reads the records subcollection. Do not move the parent fields into record entities or omit the parent fields from the physical model. Whether the parent is legacy, manually seeded, or maintained elsewhere is unknown.
- **Telemetry freshness:** the screenshot confirms `sensors.timestamp`. The inspected snapshot parser instead sets its local `lastUpdated` to `DateTime.now()` after changes. Database sample time and app update time are therefore distinct.
- **Temperature case:** stored `Temperature` has a capital T. The app accepts lowercase `temperature` as a fallback; the fallback is not confirmed as a second stored field.
- **Missing telemetry:** missing/unparseable numeric values are marked unavailable. The parser accepts numeric strings as well as numbers. Pump states accept booleans and compatibility representations; missing values become false. The ERD shows observed boolean/numeric types rather than every tolerated input representation.
- **Settings:** app writes an integer percentage in 0–100 and duration in seconds in 1–180. Default local settings are 45 percent and 30 seconds. The screenshot's 50 percent and 60 seconds are sample values, not defaults. `irrigationMode` is normalized to `auto` or `manual`, but code explicitly says the hardware applies only threshold and duration. A stored mode is not evidence of a physical manual Start/Stop command.
- **History validation:** `historyTimeStamp` must be a Firestore Timestamp and `averageMoisture` must be numeric, or the app skips the record. Humidity and temperature are optional numeric fields. `pumpStatus` accepts boolean or a legacy numeric bitmask; absent/unrecognized values resolve to false.
- **History timing:** code documents ten-minute aggregate windows; `historyTimeStamp` is the window end, and the record ID convention is the window start. Parent-document timestamps have no verified update semantics.
- **Profiles:** `email`, `name`, `photoUrl`, and `phoneNumber` are conditional on values available at first profile creation. Later sign-ins update only `lastSignIn`; these copied identity fields are not guaranteed to remain synchronized with Firebase Authentication.
- **Out of scope for stored entities:** presets, local pairing, notification tracking, BLE command results, and chart statistics are local or derived state, not evidenced Firestore collections.

## Verification limits

The four screenshots show `history`, `sensors`, `thresholds`, and `users` in the collection list. They establish selected field examples, not a full schema census or enforced nullability. Individual history records, all user-profile variations, security rules, indexes, gateway writes, and firmware were not inspected live. No security-rule or foreign-key enforcement is inferred. The available evidence is sufficient for this bounded, as-implemented ERD; a full export or authenticated inventory would be needed to certify every stored field across all documents.
