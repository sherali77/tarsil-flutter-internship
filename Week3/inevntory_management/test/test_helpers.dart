import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

class FakeLocation implements LocationServiceInterface {
  final LocationModel location;
  FakeLocation(this.location);

  @override
  Future<LocationModel> getLocation() async => location;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

// The real provider, repository and database, with a fake server and GPS.
class TestApp {
  final DatabaseService db;
  final ItemProvider provider;
  final List<String> requests; // for example "GET /api/handovers/7"

  TestApp._(this.db, this.provider, this.requests);

  factory TestApp({
    LocationModel? location,
    SignatureEncoder? encoder,
    int serverStatus = 200,
    String serverBody = '[]',
  }) {
    final requests = <String>[];
    late final DatabaseService db;
    final queue = SyncQueueService(() => db.database);
    db = DatabaseService(queue: queue, dbName: inMemoryDatabasePath);
    final client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      return http.Response(serverBody, serverStatus);
    });
    final api = ApiService(
      HttpClient(client: client),
      baseUrl: 'https://fake.test/api',
    );
    final repo = ItemRepo(
      queue: queue,
      api: api,
      sync: SyncService(queue: queue, api: api, db: db),
      db: db,
      locationService: FakeLocation(
        location ??
            LocationModel(latitude: 31.5, longitude: 74.3, accuracy: 12),
      ),
      signatureEncoder: encoder ?? SignatureEncoder(),
    );
    return TestApp._(db, ItemProvider(itemrepo: repo), requests);
  }

  Future<void> addItem() => db.addItem(
    Item(
      localId: 'item-1',
      name: 'Laptop',
      price: 1000,
      sku: 'LAP-01',
      stock: 5,
    ),
  );

  Future<int> handoverCount() async => (await db.getAllHandovers()).length;

  Future<int> queueCount() async =>
      (await (await db.database).query('sync_queue')).length;
}
