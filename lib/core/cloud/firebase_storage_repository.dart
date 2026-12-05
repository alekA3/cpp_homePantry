// Адаптер Firebase Storage для Web і Windows, який працює з байтами.
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import 'cloud_repositories.dart';

class FirebaseStorageRepository implements StorageRepository {
  FirebaseStorageRepository(this._storage);
  final FirebaseStorage _storage;

  @override
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
    void Function(double progress) onProgress,
  ) async {
    final task = _storage
        .ref(path)
        .putData(bytes, SettableMetadata(contentType: contentType));
    final progress = task.snapshotEvents.listen(
      (snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      },
      onError: (Object error) {
        // Помилка завдання надходить виклику, який очікує task.
      },
    );
    try {
      final completed = await task;
      return await completed.ref.getDownloadURL();
    } finally {
      await progress.cancel();
    }
  }

  @override
  Future<void> delete(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }
}
