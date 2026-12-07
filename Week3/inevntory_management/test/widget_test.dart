import 'package:flutter_test/flutter_test.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/core/errors/error_mapper.dart';
import 'package:inevntory_management/core/errors/faliure.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:inevntory_management/presentation/utils/item_validator.dart';

void main() {
  group('Item model tests', () {
    test('toDbmap and fromDbmap keep all item fields', () {
      final date = DateTime.parse('2026-12-06T10:00:00.000');
      final item = Item(
        localId: 'local-1',
        remoteId: '10',
        name: 'Apple',
        price: 19.99,
        sku: 'APL-01',
        stock: 15,
        syncStatus: 'synced',
        updatedAt: date,
      );

      final map = item.toDbmap();
      final decoded = Item.fromDbmap(map);

      expect(decoded.localId, 'local-1');
      expect(decoded.remoteId, '10');
      expect(decoded.name, 'Apple');
      expect(decoded.price, 19.99);
      expect(decoded.sku, 'APL-01');
      expect(decoded.stock, 15);
      expect(decoded.syncStatus, 'synced');
      expect(decoded.updatedAt, date);
    });

    test('fromApimap reads MockAPI localId when id is missing', () {
      final apiJson = {
        'localId': '16',
        'name': 'Lock',
        'sku': 'LCK-16',
        'price': 30,
        'stock': 300,
        'updatedAt': '2026-12-06T16:06:53.018',
      };

      final item = Item.fromApimap(apiJson, localId: 'uuid-123');

      expect(item.localId, 'uuid-123');
      expect(item.remoteId, '16');
      expect(item.name, 'Lock');
      expect(item.price, 30);
      expect(item.stock, 300);
    });

    test('fromApimap reads standard id when present', () {
      final apiJson = {
        'id': '25',
        'name': 'Pen',
        'sku': 'PEN-25',
        'price': 50,
        'stock': 20,
      };

      final item = Item.fromApimap(apiJson, localId: 'uuid-456');

      expect(item.remoteId, '25');
      expect(item.name, 'Pen');
    });
  });

  group('SyncQueueModel tests', () {
    test('toMap and fromMap keep queue details', () {
      final created = DateTime.parse('2026-12-06T12:00:00.000');
      final queueItem = SyncQueueModel(
        id: 1,
        localId: 'local-1',
        remoteId: '10',
        operation: 'update',
        payload: '{"name":"Apple"}',
        status: 'pending',
        createdAt: created,
      );

      final map = queueItem.toMap();
      final decoded = SyncQueueModel.fromMap(map);

      expect(decoded.id, 1);
      expect(decoded.localId, 'local-1');
      expect(decoded.remoteId, '10');
      expect(decoded.operation, 'update');
      expect(decoded.status, 'pending');
      expect(decoded.createdAt, created);
    });
  });

  group('ItemValidator tests', () {
    final validator = ItemValidator();

    test('validates name, price, sku, and stock', () {
      expect(validator.nameValidate(''), isNotNull);
      expect(validator.nameValidate('Laptop'), isNull);

      expect(validator.priceValidate(''), isNotNull);
      expect(validator.priceValidate('0'), isNotNull);
      expect(validator.priceValidate('abc'), isNotNull);
      expect(validator.priceValidate('100'), isNull);
      expect(validator.priceValidate('19.99'), isNull);

      expect(validator.skuValidate('  '), isNotNull);
      expect(validator.skuValidate('SKU-1'), isNull);

      expect(validator.stockValidate('-1'), isNotNull);
      expect(validator.stockValidate('abc'), isNotNull);
      expect(validator.stockValidate('0'), isNull);
    });
  });

  group('ErrorMapper tests', () {
    test('maps common exceptions to user-friendly failures', () {
      expect(
        ErrorMapper.map(NetworkException(message: 'No internet')),
        isA<NetworkFailure>(),
      );
      expect(
        ErrorMapper.map(NotFoundException(message: 'Not found')),
        isA<NotFoundFailure>(),
      );
      expect(
        ErrorMapper.map(TimeOutException(message: 'Timeout')),
        isA<TimeOutFailure>(),
      );
      expect(
        ErrorMapper.map(ValidationException(message: 'Bad input')),
        isA<ValidationFailure>(),
      );
    });
  });
}
