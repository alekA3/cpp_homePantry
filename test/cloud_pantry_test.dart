// Моделі Firestore, валідація та стан інвентарю з тестовими репозиторіями.
import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_pantry/core/cloud/cloud_models.dart';
import 'package:home_pantry/core/cloud/cloud_repositories.dart';
import 'package:home_pantry/core/cloud/firestore_codec.dart';
import 'package:home_pantry/core/cloud/media_provider.dart';
import 'package:home_pantry/core/cloud/reminder_provider.dart';
import 'package:home_pantry/core/pantry/pantry_models.dart';
import 'package:home_pantry/core/pantry/pantry_provider.dart';
import 'package:home_pantry/core/validation/form_validators.dart';

void main() {
  test('JSON and Firestore use independent date formats', () {
    final stock = _stock(date: DateTime(2030, 7, 20));
    expect(
      StockItem.fromJson(stock.toJson()).expirationDate,
      stock.expirationDate,
    );
    final fields = encodeStock(stock);
    expect(
      fields['expirationDate'],
      Timestamp.fromDate(DateTime.utc(2030, 7, 20)),
    );
    final decoded = decodeStock(stock.id, fields);
    expect(decoded.expirationDate, stock.expirationDate);
    expect(decoded.createdAt.millisecondsSinceEpoch, 0);
    expect(decoded.photoUrl, isNull);

    final profile = decodeProfile('u', {
      'name': 'Олена',
      'email': 'o@example.com',
      'photoUrl': null,
      'reminderSettings': encodeSettings(
        const ReminderSettings(expiration: false),
      ),
    });
    expect(profile.settings.expiration, isFalse);
    expect(profile.createdAt, isNull);
    final media = MediaFile(
      id: 'id',
      fileName: 'avatar.png',
      contentType: 'image/png',
      size: 3,
      downloadUrl: 'https://example.com/avatar.png',
      storagePath: 'users/u/profile/id',
      entityType: 'profile',
      entityId: 'u',
    );
    expect(
      decodeMedia(media.id, encodeMedia(media)).storagePath,
      media.storagePath,
    );
  });

  test(
    'expiration is date-only and low quantity is strictly below the minimum',
    () {
      final today = DateTime(2030, 7, 20, 23, 58);
      final expired = _stock(date: DateTime(2030, 7, 19), quantity: 1);
      final todayItem = _stock(date: DateTime(2030, 7, 20), quantity: 2);
      final upcoming = _stock(date: DateTime(2030, 7, 27), quantity: 3);
      final later = _stock(date: DateTime(2030, 7, 28), quantity: 3);
      const settings = ReminderSettings();
      expect(remindersForStock(expired, settings, today).map((r) => r.type), [
        ReminderType.expired,
        ReminderType.lowStock,
      ]);
      expect(
        remindersForStock(todayItem, settings, today).single.type,
        ReminderType.expiring,
      );
      expect(
        remindersForStock(upcoming, settings, today).single.id,
        'stock_expiring',
      );
      expect(remindersForStock(later, settings, today), isEmpty);
      expect(
        remindersForStock(
          expired,
          const ReminderSettings(expiration: false, lowStock: false),
          today,
        ),
        isEmpty,
      );
      final reminder = remindersForStock(expired, settings, today).first;
      expect(
        decodeReminder(encodeReminder(reminder)).scheduledAt
            .isAtSameMomentAs(reminder.scheduledAt),
        isTrue,
      );
      expect(todayItem.isLowStock, isFalse);
      expect(expired.isLowStock, isTrue);
    },
  );

  test('validators accept decimal commas and inspect photo signatures', () {
    expect(validateName('Марія Коваль'), isNull);
    expect(validateEmail('name@example.org'), isNull);
    expect(validateEmail('bad.example.org'), isNotNull);
    expect(validateQuantity('1,5'), isNull);
    for (final input in ['-1', 'NaN', 'Infinity', '1e16']) {
      expect(validateQuantity(input), isNotNull);
    }
    final png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    expect(PhotoSelection.validate('тест.PNG', png).contentType, 'image/png');
    expect(
      () => PhotoSelection.validate('тест.jpg', png),
      throwsFormatException,
    );
    expect(
      () => PhotoSelection.validate('тест.png', Uint8List(maxPhotoBytes + 1)),
      throwsFormatException,
    );
  });

  test(
    'cloud provider loads, recovers from an error, and tracks CRUD snapshots',
    () async {
      final pantries = _Pantries();
      final categories = _Categories();
      final stock = _Stock();
      final provider = PantryProvider.cloud(
        pantries: pantries,
        categories: categories,
        items: stock,
      );
      addTearDown(() async {
        provider.dispose();
        await Future.wait([
          pantries.changes.close(),
          categories.changes.close(),
          stock.changes.close(),
        ]);
      });

      expect(provider.isLoading, isTrue);
      await provider.initialized;
      expect(provider.isReady, isTrue);
      expect(provider.pantries, isEmpty);
      stock.changes.addError(StateError('емоційний стан'));
      await Future<void>.delayed(Duration.zero);
      expect(provider.storageError, isNotNull);
      await provider.load();
      expect(provider.storageError, isNull);

      await provider.savePantry(name: 'Кухня', description: '');
      final id = provider.pantries.single.id;
      await provider.savePantry(id: id, name: 'Полиця', description: '');
      await provider.saveCategory(name: 'Їжа');
      final categoryId = provider.categories.single.id;
      Future<void> add(String name, double quantity) => provider.saveItem(
        pantryId: id,
        name: name,
        categoryId: categoryId,
        brand: 'Марка',
        quantity: quantity,
        unit: 'кг',
        minimumQuantity: 2,
        expirationDate: null,
        notes: '',
      );
      await add('Рис', 4);
      await add('Гречка', 1);
      expect(provider.pantries.single.name, 'Полиця');
      expect(
        provider
            .filteredItems(query: 'марка', sort: StockSort.quantity)
            .map((item) => item.name),
        ['Гречка', 'Рис'],
      );
      expect(
        provider.filteredItems(filter: StockFilter.lowStock).single.name,
        'Гречка',
      );
      await provider.deleteItem(provider.items.last.id);
      expect(provider.items.single.name, 'Рис');
      await provider.deleteCategory(categoryId);
      await provider.deletePantry(id);
      expect(provider.categories, isEmpty);
      expect(provider.pantries, isEmpty);
    },
  );

  test('failed metadata commit compensates the uploaded file', () async {
    final metadata = _Media();
    final storage = _Files();
    final provider = MediaProvider('user', metadata, storage);
    addTearDown(() async {
      provider.dispose();
      await metadata.changes.close();
    });
    final selection = PhotoSelection.validate(
      'photo.jpg',
      Uint8List.fromList([255, 216, 255]),
    );
    await expectLater(
      provider.save(
        selection,
        entityType: 'profile',
        entityId: 'user',
        commit: (_) async => throw StateError('metadata rejected'),
      ),
      throwsStateError,
    );
    expect(storage.deleted, ['users/user/profile/id1']);
    expect(metadata.entities, isEmpty);
    expect(provider.progress, isNull);
  });

  test(
    'private photos resolve by reference and cleanup uses the original storage',
    () async {
      final metadata = _Media();
      final privateStorage = _PrivateFiles();
      final legacyStorage = _Files();
      final provider = MediaProvider(
        'user',
        metadata,
        privateStorage,
        legacyStorage: legacyStorage,
      );
      addTearDown(() async {
        provider.dispose();
        await metadata.changes.close();
      });
      final bytes = Uint8List.fromList([255, 216, 255]);
      final photo = PhotoSelection.validate('photo.jpg', bytes);
      await provider.save(
        photo,
        entityType: 'profile',
        entityId: 'user',
        commit: metadata.create,
      );
      final current = metadata.entities.values.single;
      expect(provider.isPrivatePhoto(current.downloadUrl), isTrue);
      expect(await provider.downloadPrivatePhoto(current.downloadUrl), bytes);

      await metadata.create(
        MediaFile(
          id: current.id,
          fileName: photo.name,
          contentType: photo.contentType,
          size: bytes.length,
          downloadUrl: current.downloadUrl,
          storagePath: current.storagePath,
          entityType: 'profile',
          entityId: 'user',
          pendingDelete: true,
        ),
      );
      await metadata.create(
        const MediaFile(
          id: 'legacy',
          fileName: 'photo.jpg',
          contentType: 'image/jpeg',
          size: 3,
          downloadUrl: 'https://firebasestorage.googleapis.com/old',
          storagePath: 'users/user/profile/legacy',
          entityType: 'profile',
          entityId: 'user',
          pendingDelete: true,
        ),
      );
      await metadata.watch().firstWhere((files) => files.isEmpty);
      expect(privateStorage.deleted, [current.storagePath]);
      expect(legacyStorage.deleted, ['users/user/profile/legacy']);
    },
  );
}

StockItem _stock({required DateTime date, double quantity = 1}) => StockItem(
  id: 'stock',
  categoryId: 'category',
  pantryId: 'pantry',
  name: 'Рис',
  brand: '',
  quantity: quantity,
  unit: 'кг',
  minimumQuantity: 2,
  expirationDate: date,
  notes: '',
  createdAt: date,
  updatedAt: date,
);

class _Memory<T> implements EntityRepository<T> {
  _Memory(this.idOf);
  final String Function(T) idOf;
  final entities = <String, T>{};
  final changes = StreamController<List<T>>.broadcast(sync: true);
  int _id = 0;

  @override
  String newId() => 'id${++_id}';

  @override
  Stream<List<T>> watch() => Stream.multi((controller) {
    controller.addSync(entities.values.toList());
    final subscription = changes.stream.listen(
      controller.addSync,
      onError: controller.addErrorSync,
      onDone: controller.closeSync,
    );
    controller.onCancel = subscription.cancel;
  });

  @override
  Future<List<T>> list() async => entities.values.toList();

  @override
  Future<T?> get(String id) async => entities[id];

  @override
  Future<void> create(T entity) async {
    entities[idOf(entity)] = entity;
    changes.add(entities.values.toList());
  }

  @override
  Future<void> delete(String id) async {
    entities.remove(id);
    changes.add(entities.values.toList());
  }

  @override
  Future<void> update(T entity) => create(entity);
}

class _Pantries extends _Memory<Pantry> implements PantryRepository {
  _Pantries() : super((value) => value.id);
}

class _Categories extends _Memory<PantryCategory>
    implements CategoryRepository {
  _Categories() : super((value) => value.id);
}

class _Stock extends _Memory<StockItem> implements StockItemRepository {
  _Stock() : super((value) => value.id);
  @override
  Future<void> save(
    StockItem item, {
    required bool creating,
    double? originalQuantity,
    MediaFile? photo,
    bool removePhoto = false,
  }) => create(item);
  @override
  Future<void> changeQuantity(String id, double delta) =>
      throw UnimplementedError();
  @override
  Future<void> setShopping(String id, bool selected) =>
      throw UnimplementedError();
}

class _Media extends _Memory<MediaFile> implements MediaRepository {
  _Media() : super((value) => value.id);
}

class _Files implements StorageRepository {
  final deleted = <String>[];
  @override
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
    void Function(double) onProgress,
  ) async {
    onProgress(1);
    return 'https://example.com/photo.jpg';
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);
}

class _PrivateFiles extends _Files implements PrivatePhotoStorage {
  final _photos = <String, Uint8List>{};
  static const _prefix = 'https://photos.example.org/private/';

  @override
  String referenceFor(String path) => '$_prefix$path';

  @override
  bool ownsReference(String reference) => reference.startsWith(_prefix);

  @override
  Future<Uint8List> download(String reference) async => _photos[reference]!;

  @override
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
    void Function(double progress) onProgress,
  ) async {
    final reference = referenceFor(path);
    _photos[reference] = bytes;
    onProgress(1);
    return reference;
  }
}
