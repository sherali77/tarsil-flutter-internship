import 'package:flutter/material.dart';
import 'package:inevntory_management/data/repositories/item_repo.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/http_client.dart';
import 'package:inevntory_management/data/services/signature_encoder.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/data/services/sync_service.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/screens/home_page.dart';
import 'package:inevntory_management/data/services/location_services.dart';
import 'package:inevntory_management/data/services/location_service_interface.dart';
import 'package:provider/provider.dart';

const apiBaseUrl = 'https://6b07e4b058419b87a438c5a0.mockapi.io/api/Item';

void main() {
  late final DatabaseService db;
  final queue = SyncQueueService(() => db.database);
  db = DatabaseService(queue: queue);

  final api = ApiService(HttpClient(), baseUrl: apiBaseUrl);
  final sync = SyncService(queue: queue, api: api, db: db);
  final LocationServiceInterface locationService = LocationService();
  final repo = ItemRepo(
    queue: queue,
    api: api,
    sync: sync,
    db: db,
    locationService: locationService,
    signatureEncoder: SignatureEncoder(),
  );

  runApp(
    ChangeNotifierProvider(
      create: (_) => ItemProvider(itemrepo: repo),
      child: const InventoryManagement(),
    ),
  );
}

class InventoryManagement extends StatelessWidget {
  const InventoryManagement({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(debugShowCheckedModeBanner: false, home: HomePage());
  }
}
