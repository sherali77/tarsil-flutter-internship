import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/repositories/item_repo.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/http_client.dart';
import 'package:inevntory_management/data/services/location_service_interface.dart';
import 'package:inevntory_management/data/services/signature_encoder.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/data/services/sync_service.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/location_model.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeLocationService implements LocationServiceInterface {
  final AppExceptions? error;
  int appSettingsOpened = 0;
  int locationSettingsOpened = 0;

  FakeLocationService({this.error});

  @override
  Future<LocationModel> getLocation() async {
    if (error != null) throw error!;
    return LocationModel(latitude: 31.5, longitude: 74.3, accuracy: 8);
  }

  @override
  Future<bool> openAppSettings() async {
    appSettingsOpened++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsOpened++;
    return true;
  }
}

class Setup {
  final DatabaseService db;
  final ItemProvider provider;
  Setup(this.db, this.provider);
}

Setup build(FakeLocationService location) {
  late final DatabaseService db;
  final queue = SyncQueueService(() => db.database);
  db = DatabaseService(queue: queue, dbName: inMemoryDatabasePath);
  final api = ApiService(
    HttpClient(client: MockClient((_) async => http.Response('[]', 200))),
    baseUrl: 'https://fake.test/api',
  );
  final sync = SyncService(queue: queue, api: api, db: db);
  final repo = ItemRepo(
    queue: queue,
    api: api,
    sync: sync,
    db: db,
    locationService: location,
    signatureEncoder: SignatureEncoder(),
  );
  return Setup(db, ItemProvider(itemrepo: repo));
}

Item item() => Item(
  localId: 'item-1',
  name: 'Laptop',
  price: 1000,
  sku: 'LAP-01',
  stock: 5,
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Location permission states', () {
    test('granted: position is returned', () async {
      final s = build(FakeLocationService());
      final pos = await s.provider.getLocationUser();

      expect(pos, isNotNull);
      expect(pos!.latitude, 31.5);
      expect(s.provider.locationMessage, 'Location Granted');
      expect(s.provider.needsAppSettings, isFalse);
      expect(s.provider.needsLocationSettings, isFalse);
      await s.db.close();
    });

    test('denied: no position, clear message', () async {
      final s = build(
        FakeLocationService(
          error: PermissionDeniedexception(message: 'denied'),
        ),
      );
      final pos = await s.provider.getLocationUser();

      expect(pos, isNull);
      expect(s.provider.locationMessage, 'Location Denied');
      expect(s.provider.needsAppSettings, isFalse);
      expect(s.provider.needsLocationSettings, isFalse);
      await s.db.close();
    });

    test('denied permanently: settings button is needed', () async {
      final s = build(
        FakeLocationService(
          error: PermissionForeverDeniedException(message: 'forever'),
        ),
      );
      final pos = await s.provider.getLocationUser();

      expect(pos, isNull);
      expect(s.provider.locationMessage, 'Location Denied Permanently');
      expect(s.provider.needsAppSettings, isTrue);
      expect(s.provider.needsLocationSettings, isFalse);
      await s.db.close();
    });

    test('location services off', () async {
      final s = build(
        FakeLocationService(error: DisabledLocationException(message: 'off')),
      );
      final pos = await s.provider.getLocationUser();

      expect(pos, isNull);
      expect(s.provider.locationMessage, 'Location Disabled');
      expect(s.provider.needsLocationSettings, isTrue);
      expect(s.provider.needsAppSettings, isFalse);
      await s.db.close();
    });

    test('timeout: message, no crash', () async {
      final s = build(
        FakeLocationService(error: TimeOutException(message: 'No signal')),
      );
      final pos = await s.provider.getLocationUser();

      expect(pos, isNull);
      expect(s.provider.needsAppSettings, isFalse);
      expect(s.provider.needsLocationSettings, isFalse);
      await s.db.close();
    });
  });

  group('Permission denied does not block the handover', () {
    test('handover saves without a location', () async {
      final s = build(
        FakeLocationService(
          error: PermissionDeniedexception(message: 'denied'),
        ),
      );
      await s.db.addItem(item());

      final pos = await s.provider.getLocationUser(); // null
      final ok = await s.provider.addHandover(
        itemLocalId: 'item-1',
        recipientName: 'Ali',
        position: pos,
        strokes: const [
          [Offset(10, 10), Offset(50, 50)],
        ],
      );

      expect(ok, isTrue);
      final saved = s.provider.latesthandover;
      expect(saved, isNotNull);
      expect(saved!.latitude, isNull);
      expect(saved.longitude, isNull);
      expect(saved.syncStatus, 'pending');
      await s.db.close();
    });
  });

  group('Settings buttons', () {
    test('open app settings and location settings reach the service', () async {
      final fake = FakeLocationService();
      final s = build(fake);

      await s.provider.openAppSettings();
      await s.provider.openLocationSettings();

      expect(fake.appSettingsOpened, 1);
      expect(fake.locationSettingsOpened, 1);
      await s.db.close();
    });
  });
}
