# Inventory Management App (Week 3 + Week 4: Handover Records)

A Flutter inventory app that works **offline first**. Items and handover records are saved in SQLite first and sent to a mock REST API (MockAPI.io) later through a persistent sync queue.

Week 3 gave the app items, a local database, a sync queue and MockAPI sync.
Week 4 adds **Handover Records**: when an item is handed to someone, the app records the recipient, the **location**, a hand-drawn **signature** and shows the handovers on a **map**. Handovers sync through the same queue.

---

## Contents

1. [Features](#features)
2. [Free tools used](#free-tools-used)
3. [Setup](#setup)
4. [Architecture](#architecture)
5. [Database schema and migration](#database-schema-and-migration)
6. [Location and permissions](#location-and-permissions)
7. [Signature design](#signature-design)
8. [Map](#map)
9. [Sync design](#sync-design)
10. [MockAPI configuration and measured behaviour](#mockapi-configuration-and-measured-behaviour)
11. [Tests](#tests)
12. [Manual test matrix](#manual-test-matrix)
13. [Known limits](#known-limits)
14. [Project structure](#project-structure)

---

## Features

**Items (Week 3)**
- Add, edit, delete and view items; everything works without internet.
- Persistent `sync_queue` for create / update / delete, processed in FIFO order.
- Manual **Sync Now** and pull-to-refresh from MockAPI that never overwrites unsynced local changes.
- Central error handling: raw exceptions are mapped to short user messages.

**Handover records (Week 4)**
- Record a handover for an item: recipient name, optional location, drawn signature.
- Signature is drawn with our own `CustomPainter` (no signature package), encoded to PNG, stored as a **base64 text** column and shown again from that text.
- Location is captured once, only when the user taps **Use my location**. It is optional: a handover can be saved without it.
- The item detail screen shows the latest handover with its sync status, failure reason and a **Sync** button.
- A map screen shows handovers that have a location, and a marker leads to its item.
- Handovers are saved offline, survive an app restart and sync after their item.

---

## Free tools used

Everything is free and needs no API key or billing account.

| Tool | Used for |
|---|---|
| Flutter / Dart | App |
| `sqflite` | Local SQLite database |
| `sqflite_common_ffi` (dev) | In-memory SQLite for tests |
| `provider` | State management |
| `http` (+ `http/testing.dart` `MockClient`) | API calls and fake API in tests |
| `uuid` | Client generated ids (`localId`, handover `id`) |
| `geolocator` | One-time location and permission states |
| `flutter_map` + `latlong2` | Map widget |
| OpenStreetMap tiles | Free tile source (attribution always shown on the map) |
| `url_launcher` | Opens the OpenStreetMap copyright page from the attribution |
| `google_fonts` | Text styles |
| MockAPI.io (free plan) | Fake REST backend |

Not used on purpose: Google Maps (needs a key and billing), any signature package, `path_provider` / files for signatures.

---

## Setup

Requirements: Flutter SDK (Dart `^3.13.5`, see `pubspec.yaml`), Android Studio or VS Code, and an emulator or phone.

```bash
git clone <YOUR_GITHUB_REPOSITORY_URL>
cd Week3/inevntory_management
flutter pub get
flutter run
```

### MockAPI project

Create a free project on MockAPI.io with **two resources**:

| Resource | Fields |
|---|---|
| `items` | `clientId`, `name`, `sku`, `price`, `stock`, `updatedAt` |
| `handovers` | `clientId`, `itemRemoteId`, `recipientName`, `latitude`, `longitude`, `accuracyMeters`, `signatureBase64`, `createdAt` |

Field names are case sensitive. A wrong spelling creates a second, duplicate field because MockAPI adds any key it receives.

Put your project URL in `lib/main.dart`:

```dart
const apiBaseUrl = 'https://<your-project-id>.mockapi.io/api/Item';
```

`ApiService` appends `/items` and `/handovers` to this base URL.

### Platform permissions

- **Android** (`AndroidManifest.xml`): `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`.
- **iOS** (`Info.plist`): `NSLocationWhenInUseUsageDescription` with a short reason text.

### Testing the location on an emulator

Use the emulator's **Extended controls > Location** (Android) or **Features > Location** (iOS simulator) to set a position. To test the other states, deny the permission or switch location services off in the device settings.

---

## Architecture

```text
Screen / Widget
      |
Provider            (state, user messages)
      |
Repository          (one entry point for the UI, maps errors)
      |
 +----+---------------+-------------------+----------------+
 |                    |                   |                |
DatabaseService   ApiService    SyncQueueService   LocationService
 |                    |                                    |
SQLite             MockAPI                          geolocator plugin
```

- `SyncService` reads the queue and calls `DatabaseService`, `SyncQueueService` and `ApiService`.
- `LocationService` implements `LocationServiceInterface`, so tests can pass a fake. The repository receives it through its constructor (`main.dart` wires the real one).
- Screens contain no SQL, geolocator, HTTP or JSON code. The dialog passes only the drawn strokes; `SignatureEncoder` turns them into base64 and checks the size. `SignatureView` still decodes the stored text for display through a small helper.
- Errors travel as `AppExceptions` -> `ErrorMapper` -> short message in the provider.

Layer rules: Screen -> Provider -> Repository -> Service. A screen never talks to a service directly.

---

## Database schema and migration

Database file `inventory.db`, **current version 6**, three tables. Foreign keys are switched on with `PRAGMA foreign_keys = ON`.

### `inventory`

| Column | Type | Notes |
|---|---|---|
| `localId` | `TEXT PRIMARY KEY` | UUID made on the phone |
| `remoteId` | `TEXT` | Id given by MockAPI after a successful create |
| `name` | `TEXT NOT NULL` | |
| `sku` | `TEXT NOT NULL` | **v6.** Unique, ignoring upper/lower case (index `idx_inventory_sku_nocase`) |
| `price` | numeric `NOT NULL` | |
| `stock` | `INT NOT NULL` | |
| `updatedAt` | `TEXT NOT NULL` | ISO-8601 |
| `syncStatus` | `TEXT NOT NULL` | `pending`, `syncing`, `synced`, `failed` |

### `sync_queue`

| Column | Type | Notes |
|---|---|---|
| `id` | `INTEGER PRIMARY KEY AUTOINCREMENT` | Order inside the queue |
| `localId` | `TEXT NOT NULL` | Item id **or** handover id (see `entityType`) |
| `remoteId` | `TEXT` | Used by delete operations |
| `operation` | `TEXT NOT NULL` | `create`, `update`, `delete` |
| `payload` | `TEXT` | JSON snapshot for items. **Empty for handovers** so the signature is not stored twice |
| `status` | `TEXT NOT NULL` | `pending`, `syncing`, `failed` |
| `createdAt` | `TEXT NOT NULL` | FIFO order |
| `lastError` | `TEXT` | Last failure reason |
| `entityType` | `TEXT NOT NULL DEFAULT 'item'` | **v5.** `item` or `handover` |

### `handover` (v4, extended in v5)

11 columns.

| Column | Type | Notes |
|---|---|---|
| `id` | `TEXT PRIMARY KEY` | UUID; also sent to the server as `clientId` |
| `itemLocalId` | `TEXT NOT NULL REFERENCES inventory(localId)` | Local foreign key |
| `recepientName` | `TEXT NOT NULL` | (spelling kept from the first version) |
| `signatureBase64` | `TEXT NOT NULL` | PNG as base64 |
| `latitude`, `longitude` | `REAL` | `NULL` when no location was captured |
| `acuracymeters` | `REAL` | Accuracy in metres (spelling kept) |
| `syncStatus` | `TEXT NOT NULL DEFAULT 'pending'` | `pending`, `syncing`, `synced`, `failed` |
| `createdAt` | `TEXT NOT NULL` | ISO-8601; latest handover = `ORDER BY createdAt DESC LIMIT 1` |
| `remoteId` | `TEXT` | **v5.** MockAPI id after a confirmed sync |
| `lastError` | `TEXT` | **v5.** Why the last sync failed |

The server item id is **not** copied into the handover table. It is read from the item row (`inventory.remoteId`) at sync time, so it cannot go out of date.

### Migrations (`onUpgrade`)

| From | To | What changes |
|---|---|---|
| 1 | 2 | `inventory` rebuilt with `localId` (text key), `remoteId`, `syncStatus`; old rows copied as `legacy-<id>`; duplicate SKUs get a suffix |
| 2 | 3 | `sync_queue` added |
| 3 | 4 | `handover` table added |
| 4 | 5 | `handover.remoteId`, `handover.lastError`, `sync_queue.entityType` (default `'item'`) |
| 5 | 6 | Duplicate SKUs renamed, unique SKU index added, records missing from the queue are queued |

Each version has its own `if (oldVersion < N)` block, so a version 1 database runs all of them and a version 5 database runs only the last. The v5 columns and the v6 SKU index are added by helpers that both a fresh install and an upgrade call, so both follow the same rules.

**Duplicate SKUs.** "LAP-1" and "lap-1" count as the same SKU. The oldest row keeps its SKU and later ones get a suffix (`lap-1-2`). No row is deleted. If the renamed item is already on the server, an `update` is queued so the server gets the new SKU.

**Records missing from the queue.** Sync only reads `sync_queue`. Items from version 1 and handovers from version 4 had no queue row, so they could never sync. The v6 step adds a `create` operation for each of them, items first.

**Why the 1 -> 2 block was edited.** Normally an old migration is never changed. This one crashed when old data had duplicate SKUs, so those users never got past version 1 and a later block could not help them.

Tests: `test/migrationv6_test.dart` upgrades v1 and v5 databases, `test/handover_db_test.dart` a v3 database and `test/handover_sync_test.dart` a v4 database. They check that old rows survive and that missing queue rows are added.

### Relation between items and handovers

| Rule | Where it is enforced |
|---|---|
| A handover needs an existing item | Local foreign key. Saving for a missing item is rejected and **nothing is queued** (handover row and queue row are written in one transaction, so both roll back) |
| An item that has handovers cannot be deleted | Blocked in `deleteItemWithQueue` with a clear message |
| A synced item missing on the server, but with handovers | `refreshFromRemote` **keeps** the local item instead of deleting it (otherwise the foreign key would abort the whole refresh) |
| Handover is sent only after its item has a server id | Checked in `SyncService` at sync time |

---

## Location and permissions

Location is requested **only when the user taps "Use my location"**, never at app start. One position is read (`getCurrentPosition`, high accuracy, 15 second limit). There is no live tracking.

| State | What the app does |
|---|---|
| Granted | Position is read. The dialog shows "Location captured" with the accuracy. Latitude, longitude and accuracy are saved |
| Denied | Message "Location Denied". The user can continue and the handover is saved **without** a location |
| Denied permanently | Message "Location Denied Permanently" and an **Open app settings** button. The handover can still be saved without a location |
| Location services off | Message "Location Disabled" and an **Open location settings** button. The handover can still be saved without a location |
| No signal / timeout | Message "Location timed out (no signal)". The handover can still be saved |
| Invalid values | Latitude must be -90 to 90, longitude -180 to 180, accuracy 0 or more. Otherwise the message is "The phone returned an invalid location" and the handover is saved without a location. Checked in the repository |
| Any other failure | Message "Unable to get location". The handover can still be saved |

On the detail screen a handover without a location shows "No location recorded", and it is not drawn on the map.

---

## Signature design

1. **Drawing.** `SignaturePad` uses a `CustomPainter` and a `Listener` (pointer events), so a stroke starts at the first touch and dots are recorded. A `GestureDetector` around it only claims vertical drags, so the dialog does not scroll while signing. `SignaturePadController` holds the strokes (list of point lists) and calls `notifyListeners()` on every change; the painter repaints from the controller.
2. **Empty check.** An empty pad is rejected with a message ("signature is required").
3. **Encoding.** `SignatureEncoder` (a service injected into the repository) draws the strokes on a white 300 x 150 canvas with `PictureRecorder`, converts it to PNG bytes and then to a base64 string.
4. **Size limit.** The limit is inside `SignatureEncoder` (`defaultMaxLength = 100000` characters, not yet based on a measurement). A longer string is refused with "Signature is too large, please sign again smaller", and nothing is saved. Base64 is about 33 percent bigger than the PNG (4 characters for every 3 bytes).
5. **Storage.** The string is stored in `handover.signatureBase64` in the same transaction as the rest of the handover (no files, no `path_provider`).
6. **List queries.** `getAllHandovers` does not select the signature column, so lists stay light. The signature is only read for a single handover.
7. **Decoding.** `SignatureView` decodes the text **once** (in `initState` and when the text changes), not on every rebuild. `decodeSignature` returns `null` for an empty or corrupt string, and the view then shows the placeholder "No signature". `Image.memory` also has an `errorBuilder` with the same placeholder.
8. **Server copy.** For a synced handover, **Load signature from server** on the detail screen calls `GET /handovers/{remoteId}` and shows that signature in the same `SignatureView`, below the local one. It is only displayed; the local record is not changed.

---

## Map

- Free OpenStreetMap tiles. "© OpenStreetMap contributors" is always visible and links to the copyright page.
- A marker is shown for every handover with a valid location. Tapping it shows the item, recipient, accuracy and sync status, with an **Open item** button.
- The map opens on the markers: one marker is centred, several are fitted on screen. It opens on Lahore only when there are none.
- Offline: a banner says "Map offline. Markers still work." Markers come from SQLite, not from the network. The banner is set by the first failed tile only, so the screen does not rebuild for every tile.
- Loading, error (with **Retry**) and "no handovers with a location yet" states are shown.

---

## Sync design

### How a handover is saved

1. The user presses Handover.
2. In **one database transaction** the app writes the `handover` row and one `sync_queue` row (`entityType = 'handover'`, `operation = 'create'`, no payload). If either fails, neither is saved.
3. The screen reads the saved handover back and shows `pending`.

### How the queue is processed (`SyncService.syncPendingItems`)

Operations are read in FIFO order (`createdAt ASC, id ASC`). The item is always queued before its handover, so the item goes first.

For an **item create**, the app first looks up `clientId` on the server (`GET /items?clientId=...`). If the item is already there because an earlier response was lost, its id is reused and no second `POST` is sent. A refresh also links such an item to its server record by `clientId` instead of adding a second local copy.

For a **handover** operation:

1. Load the handover row. If it no longer exists, drop the queue row.
2. Read the item's server id from `inventory.remoteId`. If the item has no server id yet, keep the handover `pending` with the reason "Item not synced yet" and carry on with the next operation (not an error).
3. Mark `syncing`.
4. **Look up `clientId` on the server first** (`GET /handovers?clientId=...`). If the handover is already there (for example the answer to a previous `POST` was lost), reuse its id and do **not** create it again.
5. Otherwise `POST /handovers` with: `clientId`, `itemRemoteId`, `recipientName`, `latitude`, `longitude`, `accuracyMeters`, `signatureBase64`, `createdAt`. Local-only fields (`syncStatus`, `lastError`, `itemLocalId`) are never sent.
6. Only after the server confirms with an id, one transaction deletes the queue row and sets `remoteId`, `syncStatus = 'synced'` and clears `lastError`.

### Statuses and failures

| Situation | Handover status | Queue row | Loop |
|---|---|---|---|
| Waiting | `pending` | `pending` | |
| Sending | `syncing` | `syncing` | |
| Confirmed by the server | `synced` | deleted | |
| No internet / timeout | `pending` | `pending` | **stops** (nothing else can reach the server either) |
| Server or other error | `failed` with `lastError` | `failed` | continues with unrelated operations |
| Item not on server yet | `pending` with reason | `pending` | continues |

- A **failed** operation is picked up again on the next sync. The **Sync** button next to the handover on the detail screen starts that sync.
- One failing item does not block unrelated items: after a non-network failure the other operations for different records still run. What does block: a network error stops the whole run, because every later request would fail the same way.
- `_isSyncing` stops two syncs from running at the same time.
- Handovers saved before they were added to the queue (version 4) are queued once, by the v6 migration.

### Item deleted while a handover is pending

Deleting an item that has handovers is **blocked locally**, so no orphan handover can be created by a local delete. The pending handover still syncs.

---

## MockAPI configuration and measured behaviour

MockAPI is a mock, not a relational database. It does not enforce foreign keys, so the link between a handover and its item is only the plain field `itemRemoteId`.

| Question | Result |
|---|---|
| Resources needed on the free plan | 2 (`items`, `handovers`) |
| Filter with no match (`?clientId=none`) | **TO FILL: 404 or empty list.** The app treats both as "not found" |
| `POST` a handover whose `itemRemoteId` does not exist | **TO FILL** (the app already refuses to send one: it waits until the item has a server id) |
| Delete an item that still has handovers | **TO FILL** (expected: MockAPI allows it and the handovers stay) |
| Largest signature string accepted | **TO FILL: ___ characters** (app limit is 100000) |
| Signature loaded back from MockAPI | **TO FILL** (use **Load signature from server** on a synced handover) |

> Fill the **TO FILL** rows with what you really observed. Do not guess.

What a real backend would add: enforced foreign keys, unique `clientId` (idempotency), validated payload size, transactions and proper delete rules.

---

## Tests

All tests use fakes. **Nothing talks to the real MockAPI**: `ApiService` gets an `HttpClient` that wraps a `MockClient`, and the database is in memory (`sqflite_common_ffi`).

```bash
dart format .
flutter analyze
flutter test
```

| File | What it covers |
|---|---|
| `widget_test.dart` | Item model, queue model, error mapper, validators |
| `handover_db_test.dart` | Save and read a handover, save without a location, missing item rejected, refresh keeps items with handovers, upgrade from v3 |
| `handover_sync_test.dart` | Upgrade from v4, handover and queue row saved or rolled back together, handover API calls, sync success, offline, item not synced yet, server error, already on the server |
| `handover_test.dart` | Retry after a failure, and no duplicate handover after a lost response |
| `migrationv6_test.dart` | Duplicate SKUs from v1 and v5, missing queue rows added, unique SKU index on fresh and upgraded databases |
| `sync_rules_test.dart` | Item sync, one failed item does not block others, offline, no duplicate item after a lost response, several edits send one update, delete rules, refresh keeps local edits |
| `location_permission_test.dart` | Every permission state with a fake location service, and a handover saved after denial |
| `handover_dialog_test.dart` | Empty name and empty signature rejected, permission messages and settings buttons |
| `signature_pad_test.dart` | A dot and a short stroke are recorded, signing does not scroll the page |
| `signature_encoder_test.dart` | PNG output, empty strokes rejected, an over-size signature is rejected and nothing is saved |
| `handover_validation_test.dart` | Missing item message, invalid coordinates (latitude 200 and others) saved without a location |
| `server_signature_test.dart` | Signature loaded from the server copy, 404, handover not synced yet |
| `signature_test.dart` | Empty and corrupt strings, base64 round trip, `SignatureView` placeholder |
| `signature_roundtrip_test.dart` | A real signature drawn, encoded, stored, read back and shown |

---

## Manual test matrix

Tick a row only after you really ran it, and keep screenshots or notes as evidence.

| Scenario | Action | Expected result | Status |
|---|---|---|---|
| Upgrade | Install an older build with data, then this build | Old items remain; new table exists; nothing fails | [ ] |
| Permission granted | Record a handover with a location | Location is saved and shown on the map | [ ] |
| Permission denied | Deny permission, then continue | Clear message; the handover saves without a location | [ ] |
| Location services off | Turn them off | Clear message and the handover can continue | [ ] |
| Empty signature | Press Handover with a blank pad | Rejected with a message | [ ] |
| Offline handover | Record one in airplane mode | Saved as `pending` and visible after restart | [ ] |
| Map offline | Open the map with no network | Markers and list work; no crash | [ ] |
| Sync success | Reconnect and sync | Handover and signature reach MockAPI; status `synced` | [ ] |
| Signature from the server | Load a handover whose signature came from MockAPI | Image shows from the string | [ ] |
| Sync failure and retry | Cause a failed upload, then retry | Failure reason visible; retry works; no false success | [ ] |
| Lost response | Lose the response after a create | No duplicate item or handover (clientId lookup) | [ ] (covered by tests) |
| Delete | Delete an item with a handover | Blocked with a clear message; nothing deleted | [ ] |
| Missing parent locally | Save a handover for a missing item | "This item no longer exists"; nothing queued | [ ] (covered by a test) |
| Parent deleted while handover pending | Try to delete the item, then sync | Delete blocked; handover still syncs | [ ] |
| Missing parent on the server | Send a handover for an item the server lacks | Result recorded above | [ ] |
| Corrupt signature | Put invalid text in the stored string | Placeholder shown, no crash | [ ] (covered by a test) |
| Signature too large | Make the limit small and sign | "Signature is too large" message, nothing saved | [ ] (covered by a test) |

---

## Known limits

Honest list of what is **not** done or not guaranteed.

**Sync and server**
- MockAPI does not enforce relations, so a handover for a missing item is only prevented by the app, not by the server.
- The server copy of a signature is loaded only when the user asks, and it is not compared with the local one automatically.
- **No exactly-once guarantee:** items and handovers are looked up by `clientId` before a create, but the lookup and the `POST` are two requests, so a first request that arrives late could still create a second record. MockAPI has no idempotency keys and no unique constraint.
- If the app closes during a sync, a record can keep showing `syncing` until the next successful sync. The operation itself is retried.
- When an item upload fails, its handover only says "Item not synced yet", not that the item must be fixed first.
- An item deleted on the server is kept if it has handovers, but still shows `synced`.
- Last-sync-wins for updates; no conflict resolution. Sync is manual (**Sync Now**), no background sync.

**Database and migration**
- `price` is `REAL` in a fresh database and `INTEGER` in one upgraded from version 1. SQLite still stores decimals correctly in both.
- Column names `recepientName` and `acuracymeters` are misspelled; renaming them needs another migration, so they were kept.

**Signature**
- The 100000 character limit is an estimate, not yet measured against MockAPI.
- Only an empty pad is rejected. A single dot is accepted, because short initials must work.

**UI**
- Only the **latest** handover of an item is shown, so an older failed handover has no visible status.
- The map's offline banner stays until the map is opened again, even if the network returns.
- Several handovers at the same place have overlapping markers.
- The map and the home screen share one loading and error state in the provider.
- A refused delete still closes the detail screen.

---

## Project structure

```text
lib/
├── core/
│   ├── errors/ (app_exceptions, error_mapper, faliure)
│   └── signature/signature_drawing.dart
├── data/
│   ├── repositories/item_repo.dart
│   └── services/
│       ├── api_service.dart
│       ├── database_service.dart
│       ├── http_client.dart
│       ├── location_service_interface.dart
│       ├── location_services.dart
│       ├── signature_encoder.dart
│       ├── sync_queue_service.dart
│       └── sync_service.dart
├── models/
│   ├── handover_model.dart
│   ├── item.dart
│   ├── location_model.dart
│   └── queue_model.dart
├── presentation/
│   ├── providers/item_provider.dart
│   ├── screens/ (home_page, create_item, detail_item, map_view, pendings_items)
│   ├── utils/ (date_format, item_validator, signature_codec)
│   └── widgets/ (handover_dialog, signature_pad, signature_view, delete_dialog, item_card, empty_state)
└── main.dart
test/
├── widget_test.dart
├── handover_db_test.dart
├── handover_dialog_test.dart
├── handover_sync_test.dart
├── handover_test.dart
├── handover_validation_test.dart
├── location_permission_test.dart
├── migrationv6_test.dart
├── server_signature_test.dart
├── signature_encoder_test.dart
├── signature_pad_test.dart
├── signature_roundtrip_test.dart
├── signature_test.dart
├── sync_rules_test.dart
└── test_helpers.dart (shared fakes)
```

## Author

**Sher Ali** (Tarsil Flutter internship)
