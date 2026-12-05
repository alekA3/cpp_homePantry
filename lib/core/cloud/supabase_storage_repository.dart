// Приватні фотографії в Supabase з авторизацією через Firebase.
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_repositories.dart';

const _projectUrl = 'https://imeogfwxjotxjavcrchk.supabase.co';
const _publishableKey = 'sb_publishable_k4f3XgbOkXYRFDS7T0m7dw_Y6d56GDW';
const _bucket = 'pantry-photos';
const _referencePrefix =
    '$_projectUrl/storage/v1/object/authenticated/$_bucket/';

class SupabaseStorageRepository implements PrivatePhotoStorage {
  SupabaseStorageRepository(FirebaseAuth auth)
    : _client = SupabaseClient(
        _projectUrl,
        _publishableKey,
        accessToken: () => _firebaseToken(auth),
      );

  final SupabaseClient _client;

  // У Firestore зберігається стабільна адреса без токена доступу.
  @override
  String referenceFor(String path) => '$_referencePrefix$path';

  @override
  bool ownsReference(String reference) =>
      reference.startsWith(_referencePrefix);

  @override
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
    void Function(double progress) onProgress,
  ) async {
    try {
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: contentType, upsert: false),
          );
    } on StorageException catch (error) {
      if (error.statusCode == '401' || error.statusCode == '403') {
        throw const PhotoAccessException(
          'Supabase відхилив доступ до фото. Перевірте налаштування сховища.',
        );
      }
      rethrow;
    }
    onProgress(1);
    return referenceFor(path);
  }

  @override
  Future<Uint8List> download(String reference) {
    if (!ownsReference(reference)) {
      throw ArgumentError('Невідоме джерело фото.');
    }
    return _client.storage
        .from(_bucket)
        .download(reference.substring(_referencePrefix.length));
  }

  @override
  Future<void> delete(String path) async {
    await _client.storage.from(_bucket).remove([path]);
  }

  static Future<String> _firebaseToken(FirebaseAuth auth) async {
    final user = auth.currentUser;
    if (user == null) {
      throw const PhotoAccessException('Для фотографій потрібно увійти.');
    }
    var result = await user.getIdTokenResult();
    // Windows SDK повертає JWT без розібраних claims. Supabase перевіряє JWT.
    if (result.claims != null && result.claims?['role'] != 'authenticated') {
      result = await user.getIdTokenResult(true);
    }
    final token = result.token;
    if (auth.currentUser?.uid != user.uid || token == null) {
      throw const PhotoAccessException('Сеанс завершився. Увійдіть знову.');
    }
    if (result.claims != null && result.claims?['role'] != 'authenticated') {
      throw const PhotoAccessException(
        'Для акаунта ще не налаштовано доступ до фотографій.',
      );
    }
    return token;
  }
}
