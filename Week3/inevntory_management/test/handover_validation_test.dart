import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/models/location_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_helpers.dart';

const strokes = [
  [Offset(20, 20), Offset(120, 90)],
];

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('missing item: clear message and nothing is queued', () async {
    final app = TestApp();

    final ok = await app.provider.addHandover(
      itemLocalId: 'deleted-item',
      recipientName: 'Ali',
      strokes: strokes,
    );

    expect(ok, isFalse);
    expect(app.provider.errormsg, 'This item no longer exists');
    expect(await app.handoverCount(), 0);
    expect(await app.queueCount(), 0);
    await app.db.close();
  });

  final invalid = {
    'latitude 200': LocationModel(latitude: 200, longitude: 74, accuracy: 5),
    'longitude 181': LocationModel(latitude: 31, longitude: 181, accuracy: 5),
    'accuracy -1': LocationModel(latitude: 31, longitude: 74, accuracy: -1),
  };
  for (final entry in invalid.entries) {
    test('${entry.key}: user is told, handover has no location', () async {
      final app = TestApp(location: entry.value);
      await app.addItem();

      final position = await app.provider.getLocationUser();
      expect(position, isNull);
      expect(app.provider.locationMessage, contains('invalid location'));

      final ok = await app.provider.addHandover(
        itemLocalId: 'item-1',
        recipientName: 'Ali',
        position: position,
        strokes: strokes,
      );

      expect(ok, isTrue);
      final saved = (await app.db.getAllHandovers()).single;
      expect(saved.latitude, isNull);
      expect(saved.longitude, isNull);
      expect(saved.acuracymeters, isNull);
      await app.db.close();
    });
  }

  test('values exactly on the limit are accepted', () async {
    final app = TestApp(
      location: LocationModel(latitude: -90, longitude: 180, accuracy: 0),
    );

    expect(await app.provider.getLocationUser(), isNotNull);
  });
}
