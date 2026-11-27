// Контракти сховищ одного користувача, незалежні від FlutterFire.
import 'dart:typed_data';

import '../pantry/pantry_models.dart';
import 'cloud_models.dart';

abstract interface class EntityRepository<T> {
  Stream<List<T>> watch();
  Future<List<T>> list();
  Future<T?> get(String id);
  String newId();
  Future<void> create(T entity);
  Future<void> update(T entity);
  Future<void> delete(String id);
}

abstract interface class PantryRepository implements EntityRepository<Pantry> {}

abstract interface class CategoryRepository
    implements EntityRepository<PantryCategory> {}

abstract interface class StockItemRepository
    implements EntityRepository<StockItem> {
  Future<void> save(
    StockItem item, {
    required bool creating,
    double? originalQuantity,
    MediaFile? photo,
    bool removePhoto = false,
  });
  Future<void> changeQuantity(String id, double delta);
  Future<void> setShopping(String id, bool selected);
}

abstract interface class UserProfileRepository {
  Stream<UserProfile?> watch();
  Future<UserProfile?> get();
  Future<void> syncIdentity(String name, String email, String? authPhoto);
  Future<void> savePhoto(MediaFile? photo);
  Future<void> saveSettings(ReminderSettings settings);
}

abstract interface class ReminderRepository
    implements EntityRepository<Reminder> {
  Future<void> reconcile(String itemId, ReminderType type);
}

abstract interface class MediaRepository
    implements EntityRepository<MediaFile> {}

abstract interface class StorageRepository {
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
    void Function(double progress) onProgress,
  );
  Future<void> delete(String path);
}

abstract interface class PrivatePhotoStorage implements StorageRepository {
  String referenceFor(String path);
  bool ownsReference(String reference);
  Future<Uint8List> download(String reference);
}

// Запит на завантаження відхилено до створення файла.
class PhotoAccessException implements Exception {
  const PhotoAccessException(this.message);
  final String message;

  @override
  String toString() => message;
}
