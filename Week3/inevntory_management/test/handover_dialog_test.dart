import 'package:flutter/material.dart';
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
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/location_model.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/widgets/handover_dialog.dart';
import 'package:provider/provider.dart';

class FakeLocationService implements LocationServiceInterface {
  final AppExceptions? error;
  FakeLocationService({this.error});

  @override
  Future<LocationModel> getLocation() async {
    if (error != null) throw error!;
    return LocationModel(latitude: 31.5, longitude: 74.3, accuracy: 12);
  }

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;
}

// Records what would be saved, so these tests never open a database.
class FakeRepo extends ItemRepo {
  final List<HandOverModel> saved = [];

  FakeRepo._({
    required super.queue,
    required super.api,
    required super.sync,
    required super.db,
    required super.locationService,
    required super.signatureEncoder,
  });

  factory FakeRepo(LocationServiceInterface location) {
    late final DatabaseService db;
    final queue = SyncQueueService(() => db.database);
    db = DatabaseService(queue: queue);
    final api = ApiService(
      HttpClient(client: MockClient((_) async => http.Response('[]', 200))),
      baseUrl: 'https://fake.test/api',
    );
    return FakeRepo._(
      queue: queue,
      api: api,
      sync: SyncService(queue: queue, api: api, db: db),
      db: db,
      locationService: location,
      signatureEncoder: SignatureEncoder(),
    );
  }

  @override
  Future<void> addToHandoverQueue(HandOverModel handover) async {
    saved.add(handover);
  }

  @override
  Future<HandOverModel?> getlatestHandover(String itemLocalId) async =>
      saved.isEmpty ? null : saved.last;
}

Future<FakeRepo> openDialog(WidgetTester tester, {AppExceptions? error}) async {
  final repo = FakeRepo(FakeLocationService(error: error));
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => ItemProvider(itemrepo: repo),
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  HandoverDialog().showHandoverConfirmation(context, 'item-1'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('empty name is rejected and nothing is saved', (tester) async {
    final repo = await openDialog(tester);

    await tester.tap(find.text('Handover'));
    await tester.pump();

    expect(find.text('Receipient name is required'), findsOneWidget);
    expect(repo.saved, isEmpty);
  });

  testWidgets('empty signature is rejected and nothing is saved', (
    tester,
  ) async {
    final repo = await openDialog(tester);

    await tester.enterText(find.byType(TextFormField), 'Ali');
    await tester.tap(find.text('Handover'));
    await tester.pump();

    expect(find.text('signature is required'), findsOneWidget);
    expect(find.text('Handover Item'), findsOneWidget); // still open
    expect(repo.saved, isEmpty);
  });

  testWidgets('permission denied: clear message, user can continue', (
    tester,
  ) async {
    await openDialog(
      tester,
      error: PermissionDeniedexception(message: 'denied'),
    );

    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Location Denied'), findsOneWidget);
    expect(find.textContaining('continue without location'), findsOneWidget);
    final save = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Handover'),
    );
    expect(save.onPressed, isNotNull);
  });

  testWidgets('denied permanently: app settings button is shown', (
    tester,
  ) async {
    await openDialog(
      tester,
      error: PermissionForeverDeniedException(message: 'denied forever'),
    );

    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();

    expect(find.text('Open app settings'), findsOneWidget);
    expect(find.text('Open location settings'), findsNothing);
  });

  testWidgets('GPS off: location settings button is shown', (tester) async {
    await openDialog(tester, error: DisabledLocationException(message: 'off'));

    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();

    expect(find.text('Open location settings'), findsOneWidget);
    expect(find.text('Open app settings'), findsNothing);
  });

  testWidgets('location granted: accuracy is shown', (tester) async {
    await openDialog(tester);

    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Location captured'), findsOneWidget);
  });
}
