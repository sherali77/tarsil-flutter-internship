# Inventory Management App

A Flutter-based Inventory Management application that allows users to manage inventory items using local SQLite storage and synchronize data with a remote REST API.

The application follows a layered architecture using **Service → Repository → Provider → UI** and implements an offline-first approach to ensure that users can manage inventory even without an internet connection.

## Features

- **Inventory Management**
  - Add new inventory items.
  - View inventory items.
  - Update existing items.
  - Delete inventory items.

- **Local Database**
  - SQLite database using `sqflite`.
  - Store inventory data locally.
  - Perform CRUD operations without an internet connection.

- **Offline-First Synchronization**
  - Load local SQLite data first on app launch (works without internet).
  - Save local changes first before syncing with the server.
  - Maintain a persistent synchronization queue (`sync_queue` table).
  - Support Create, Update, and Delete operations.
  - Manually push pending changes using the **Sync Now** button.
  - Pull and merge latest products from MockAPI (`refreshFromRemote`) without overwriting unsynced local changes.
  - Keep operations as `pending` when offline/timed out, and mark `failed` only on technical errors for retry.

- **API Integration**
  - Integrate with MockAPI.io.
  - Perform REST API requests.
  - Handle API responses and errors.

- **State Management**
  - Manage application state using Provider.
  - Update the UI when inventory data changes.

- **Error Handling**
  - Custom application exceptions.
  - Centralized error handling.
  - Handle network, timeout, database, and server errors.

## Tech Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform application development |
| Dart | Programming language |
| SQLite / sqflite | Local database |
| Provider | State management |
| MockAPI.io | Remote REST API |
| HTTP | API communication |
| UUID | Generate unique local IDs |

## Architecture

The project follows a layered architecture to separate responsibilities and keep the code organized.

```text
UI
 |
 v
Provider
 |
 v
Repository
 |
 +----------------------+
 |                      |
 v                      v
Database Service     API Service
 |                      |
 v                      v
SQLite Database       MockAPI
 |
 v
Sync Queue Service
```

### Layer Responsibilities

**1. UI Layer**
- Displays inventory items.
- Provides forms for adding and editing items.
- Allows users to trigger synchronization.

**2. Provider Layer**
- Manages application state.
- Communicates with the repository.
- Notifies the UI when data changes.

**3. Repository Layer**
- Acts as a bridge between the Provider and data services.
- Handles local data operations.
- Adds synchronization operations to the queue.

**4. Service Layer**
- `DatabaseService`: Handles SQLite database operations.
- `ApiService`: Handles remote API requests.
- `SyncQueueService`: Manages queued synchronization operations.
- `SyncService`: Processes queued operations and synchronizes local data with the remote server.

## Offline-First Synchronization

The application uses a local-first synchronization strategy.

Instead of depending on an internet connection for every operation, changes are first stored in the local SQLite database and then synchronized with the remote API.

### How Synchronization Works

1. A user performs an inventory operation (Add, Edit, or Delete).
2. The change is saved in the local SQLite database inside a transaction.
3. A corresponding operation is added to the `sync_queue` table.
4. When the internet is available, pressing **Sync Now** runs `SyncService.syncPendingItems()`, which processes queued operations in FIFO order (`createdAt ASC, id ASC`).
5. On a successful API response, the queue operation is marked `done` and the local item's `syncStatus` becomes `synced` (if no more operations remain for that item).
6. If the device is offline or times out, the status stays `pending`; if a technical/API error occurs, it becomes `failed` and can be retried later.
7. Pulling down to refresh (or tapping the **Refresh from server** icon) runs `refreshFromRemote()`: it pushes pending changes first, fetches items from MockAPI (`GET /items`), inserts new remote items, updates already-`synced` local items, and skips any local `pending`, `failed`, or pending-delete items.

### Database Schema & Migration

The SQLite database (`inventory.db`, current version `3`) contains two tables:

#### 1. `inventory`
| Column | Type | Purpose |
|---|---|---|
| `localId` | `TEXT PRIMARY KEY` | Client-generated UUID (`uuid` package) |
| `remoteId` | `TEXT` (nullable) | ID assigned by MockAPI after `POST` |
| `name` | `TEXT NOT NULL` | Product name |
| `price` | `INT NOT NULL` | Numeric price (`> 0`) |
| `sku` | `TEXT NOT NULL` | Product SKU code |
| `stock` | `INT NOT NULL` | Quantity (`>= 0`) |
| `updatedAt` | `TEXT NOT NULL` | ISO-8601 timestamp of last local change |
| `syncStatus` | `TEXT NOT NULL` | `pending`, `synced`, or `failed` |

#### 2. `sync_queue`
| Column | Type | Purpose |
|---|---|---|
| `id` | `INTEGER PRIMARY KEY AUTOINCREMENT` | Queue row ID |
| `localId` | `TEXT NOT NULL` | Links operation to local item |
| `remoteId` | `TEXT` (nullable) | Remote MockAPI ID if known |
| `operation` | `TEXT NOT NULL` | `create`, `update`, or `delete` |
| `payload` | `TEXT` (nullable) | JSON snapshot of item data |
| `status` | `TEXT NOT NULL` | `pending`, `failed`, or `done` |
| `createdAt` | `TEXT NOT NULL` | ISO-8601 timestamp for FIFO ordering |
| `lastError` | `TEXT` (nullable) | Last error message when failed |

#### Schema Migration (`onUpgrade`)
- **Version 1 → 2:** Rebuilt the `inventory` table to replace integer `id` with `localId` (`TEXT PRIMARY KEY`), added `remoteId` and `syncStatus`, copied existing rows (`'legacy-' || id`), and dropped the old table.
- **Version 2 → 3:** Added the `sync_queue` table for persistent offline operations.

### Supported Queue Operations

| Operation | Description |
|---|---|
| `create` | Creates a new item on the remote server. |
| `update` | Updates an existing remote item. |
| `delete` | Deletes an item from the remote server. |

### Synchronization Status

| Status | Meaning |
|---|---|
| `pending` | Operation is waiting to be synchronized. |
| `synced` | Local item is successfully synchronized. |
| `failed` | Synchronization encountered an error. |
| `done` | Queue operation has been completed. |

## ID Management

The application uses separate identifiers for local inventory records and remote server records.

- **localId:** A UUID generated locally to uniquely identify an inventory item.
- **remoteId:** The ID generated by the remote API after an item is created.
- **Queue ID:** Identifies an individual operation in the synchronization queue.

This separation allows inventory items to be created and managed locally before they are uploaded to the server.

## Project Structure

```text
lib/
│
├── core/
│   └── errors/
│       ├── app_exceptions.dart
│       ├── faliure.dart
│       └── error_mapper.dart
│
├── data/
│   ├── repositories/
│   │   └── item_repo.dart
│   │
│   └── services/
│       ├── api_service.dart
│       ├── database_service.dart
│       ├── http_client.dart
│       ├── sync_queue_service.dart
│       └── sync_service.dart
│
├── models/
│   ├── item.dart
│   └── queue_model.dart
│
├── presentation/
│   ├── providers/
│   │   └── item_provider.dart
│   ├── screens/
│   │   ├── create_item.dart
│   │   ├── detail_Item.dart
│   │   └── home_page.dart
│   ├── utils/
│   │   ├── date_format.dart
│   │   └── item_validator.dart
│   └── widgets/
│       ├── delete_dialog.dart
│       ├── empty_state.dart
│       └── item_card.dart
│
└── main.dart
```

## Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or VS Code
- An emulator or physical device

### Installation

**1. Clone the repository**

```bash
git clone <YOUR_GITHUB_REPOSITORY_URL>
```

**2. Navigate to the project directory**

```bash
cd Week3/inevntory_management
```

**3. Install dependencies**

```bash
flutter pub get
```

**4. Run the application**

```bash
flutter run
```

## API Configuration

The application uses MockAPI.io as its remote backend.

Base URL configured inside `ApiService`:

```text
https://6b07e4b058419b87a438c5a0.mockapi.io/api/Item
```

Resource endpoints used:
- `GET /items` — Fetch all remote products
- `POST /items` — Create a new product
- `PATCH /items/:remoteId` — Update an existing product
- `DELETE /items/:remoteId` — Delete a product

*Note:* The MockAPI resource returns its generated ID in `localId` (for example `"16"`), so `Item.fromApimap` checks `(map['id'] ?? map['localId'])` to store the correct `remoteId`.

## Testing & Verification

### Automated Checks
Run the unit tests and static analyzer locally:

```bash
flutter analyze
flutter test
```

### Manual Test Matrix

| Scenario | Action | Expected Result | Status |
|---|---|---|---|
| Fresh install | Launch app with no local products | Clear empty state; no crash | [ ] Pass |
| Local CRUD | Add, edit, and delete a product | List updates and persists after restart | [ ] Pass |
| API refresh success | Refresh while online | Remote data saved locally and displayed | [ ] Pass |
| API refresh failure | Refresh with internet disabled | Cached products stay visible; SnackBar error shown | [ ] Pass |
| Offline write | Add/edit/delete while offline | Local operation succeeds; status stays `pending` | [ ] Pass |
| App restart | Close app with pending work and reopen | Products and `pending` status remain available | [ ] Pass |
| Sync success | Reconnect and press Sync Now | Queued operations sync and become `synced` | [ ] Pass |
| Sync failure/retry | Trigger a server/404 failure, then retry | Status becomes `failed` and remains recoverable | [ ] Pass |
| Validation | Submit empty name, price `<= 0`, or stock `< 0` | Invalid input rejected with form validation message | [ ] Pass |

## Known Limitations (Idempotency & Prototype Scope)

- **Duplicate `POST` Risk on Mid-Sync Crash:** If the app sends a `POST` request that succeeds on MockAPI, but the app closes or loses connection before saving the returned `remoteId` and marking the queue item `done`, retrying that `POST` will create a duplicate item on MockAPI. On the client side, the app generates a stable `localId` (UUID) and marks queue items `done` only after an HTTP `2xx` response, but full duplicate prevention requires **server-side idempotency key support**, which MockAPI does not provide.
- **No Server-Side Conflict Resolution:** Updates use a simple last-sync-wins approach on the client, and `refreshFromRemote()` protects local `pending`/`failed` rows from being overwritten.
- **Manual Sync Only:** Background sync (`WorkManager`) is intentionally out of scope for this prototype.

## Future Improvements

- Automatic background synchronization.
- Better retry strategies.
- Duplicate request protection.
- Improved synchronization conflict handling.
- More comprehensive unit and integration tests.

## Author

**Sher Ali**

Bachelor's Degree in Computer Science

---

*Built with Flutter and Dart.*
