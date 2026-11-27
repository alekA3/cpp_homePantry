// Вибір, валідація, завантаження та прибирання фотографій.
import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'cloud_models.dart';
import 'cloud_repositories.dart';

const maxPhotoBytes = 5 * 1024 * 1024;

class PhotoSelection {
  const PhotoSelection(this.name, this.bytes, this.contentType);
  final String name;
  final Uint8List bytes;
  final String contentType;

  factory PhotoSelection.validate(String name, Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxPhotoBytes) {
      throw const FormatException('Розмір фотографії має бути до 5 МБ.');
    }
    if (name.isEmpty || name.runes.length > 160) {
      throw const FormatException('Назва файлу має містити до 160 символів.');
    }
    bool matches(int offset, List<int> signature) =>
        bytes.length >= offset + signature.length &&
        listEquals(bytes.sublist(offset, offset + signature.length), signature);
    final extension = name.split('.').last.toLowerCase();
    final String type;
    if ((extension == 'jpg' || extension == 'jpeg') &&
        matches(0, [255, 216, 255])) {
      type = 'image/jpeg';
    } else if (extension == 'png' &&
        matches(0, [137, 80, 78, 71, 13, 10, 26, 10])) {
      type = 'image/png';
    } else if (extension == 'webp' &&
        matches(0, [82, 73, 70, 70]) &&
        matches(8, [87, 69, 66, 80])) {
      type = 'image/webp';
    } else {
      throw const FormatException(
        'Оберіть коректне зображення JPEG, PNG або WebP.',
      );
    }
    return PhotoSelection(name, bytes, type);
  }
}

class MediaProvider extends ChangeNotifier {
  MediaProvider(this.uid, this._media, this._storage, {this._legacyStorage}) {
    _subscription = _media.watch().listen(
      (files) {
        _pending = files.where((file) => file.pendingDelete).toList();
        unawaited(_clean());
      },
      onError: (Object error) {
        _setCleanupError('Не вдалося завантажити чергу очищення фотографій.');
      },
    );
    _retry = Timer.periodic(const Duration(minutes: 1), (_) {
      if (cleanupError != null && _pending.isNotEmpty) unawaited(_clean());
    });
  }

  final String uid;
  final MediaRepository _media;
  final StorageRepository _storage;
  final StorageRepository? _legacyStorage;
  PrivatePhotoStorage? get _privateStorage => switch (_storage) {
    final PrivatePhotoStorage storage => storage,
    _ => null,
  };

  bool isPrivatePhoto(String reference) =>
      _privateStorage?.ownsReference(reference) ?? false;

  Future<Uint8List> downloadPrivatePhoto(String reference) =>
      _privateStorage!.download(reference);
  late final StreamSubscription<List<MediaFile>> _subscription;
  late final Timer _retry;
  List<MediaFile> _pending = [];
  bool _cleaning = false;
  bool _disposed = false;
  String? cleanupError;
  double? progress;

  Future<PhotoSelection?> pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
      withData: false,
      withReadStream: true,
    );
    if (result == null) return null;
    final file = result.files.single;
    if (file.size <= 0 || file.size > maxPhotoBytes) {
      throw const FormatException('Розмір фотографії має бути до 5 МБ.');
    }
    final stream = file.readStream;
    if (stream == null) throw StateError('Не вдалося прочитати файл.');
    final data = BytesBuilder();
    await for (final chunk in stream) {
      if (data.length + chunk.length > maxPhotoBytes) {
        throw const FormatException('Розмір фотографії має бути до 5 МБ.');
      }
      data.add(chunk);
    }
    return PhotoSelection.validate(file.name, data.takeBytes());
  }

  // Спочатку завантажуємо новий файл. Потім виклик commit прив’язує його
  // до запису у Firestore й додає попереднє фото до черги видалення.
  Future<void> save(
    PhotoSelection selected, {
    required String entityType,
    required String entityId,
    required Future<void> Function(MediaFile photo) commit,
  }) async {
    if (progress != null) throw StateError('Інше фото вже завантажується.');
    final id = _media.newId();
    final folder = entityType == 'profile'
        ? 'profile'
        : 'stock_items/$entityId';
    final path = 'users/$uid/$folder/$id';
    // Адреса визначає сховище черги очищення, навіть якщо upload поверне помилку.
    String? url = _privateStorage?.referenceFor(path);
    _setProgress(0);
    try {
      url = await _storage.upload(
        path,
        selected.bytes,
        selected.contentType,
        _setProgress,
      );
      await commit(
        MediaFile(
          id: id,
          fileName: selected.name,
          contentType: selected.contentType,
          size: selected.bytes.length,
          downloadUrl: url,
          storagePath: path,
          entityType: entityType,
          entityId: entityId,
        ),
      );
    } on PhotoAccessException {
      rethrow;
    } catch (_) {
      // Якщо завантаження або запис метаданих обірвалися, прибираємо новий файл.
      // Коли видалити його одразу не вдалося, додаємо файл до черги повторів.
      try {
        await _storage.delete(path);
      } catch (_) {
        try {
          await _media.create(
            MediaFile(
              id: id,
              fileName: selected.name,
              contentType: selected.contentType,
              size: selected.bytes.length,
              downloadUrl: url ?? '',
              storagePath: path,
              entityType: entityType,
              entityId: entityId,
              pendingDelete: true,
            ),
          );
        } catch (_) {
          _setCleanupError(
            'Не вдалося прибрати файл $path. Перевірте Storage.',
          );
        }
      }
      rethrow;
    } finally {
      _setProgress(null);
    }
  }

  Future<void> _clean() async {
    if (_cleaning || _disposed || _pending.isEmpty) return;
    _cleaning = true;
    final attempted = <String>{};
    String? failure;
    try {
      while (!_disposed) {
        final file = _pending
            .where((file) => !attempted.contains(file.id))
            .firstOrNull;
        if (file == null) break;
        attempted.add(file.id);
        try {
          final storage = isPrivatePhoto(file.downloadUrl)
              ? _storage
              : _legacyStorage ?? _storage;
          await storage.delete(file.storagePath);
          // Запис черги зникає лише після підтвердження від файлового сховища.
          await _media.delete(file.id);
        } catch (_) {
          failure = 'Не вдалося прибрати старе фото. Видалення повториться автоматично.';
        }
      }
    } finally {
      _cleaning = false;
      _setCleanupError(failure);
    }
  }

  void _setCleanupError(String? message) {
    cleanupError = message;
    if (!_disposed) notifyListeners();
  }

  void _setProgress(double? value) {
    progress = value;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retry.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
