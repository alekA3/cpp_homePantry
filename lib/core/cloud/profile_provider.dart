// Стан профілю та синхронізація підтверджених полів Firebase Auth.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/auth_repository.dart';
import 'cloud_models.dart';
import 'cloud_repositories.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider(
    this._profiles,
    this._auth,
    this.uid, {
    this._isPrivatePhoto,
  }) {
    _subscribe();
    _identity = _auth.userChanges.listen((user) {
      if (user?.uid == uid) unawaited(_sync(user!));
    }, onError: _onReadError);
    final user = _auth.currentUser;
    if (user?.uid == uid) unawaited(_sync(user!));
  }

  final UserProfileRepository _profiles;
  final AuthRepository _auth;
  final String uid;
  final bool Function(String)? _isPrivatePhoto;
  late StreamSubscription<UserProfile?> _subscription;
  late final StreamSubscription<AuthUser?> _identity;
  UserProfile? profile;
  String? error;
  bool _disposed = false;
  Future<void> _writes = Future.value();
  Future<void> _photoWrites = Future.value();

  void _subscribe() {
    _subscription = _profiles.watch().listen((value) {
      profile = value;
      if (!_disposed) notifyListeners();
      if (value != null) {
        _photoWrites = _photoWrites.then((_) => _syncPhoto(value));
      }
    }, onError: _onReadError);
  }

  Future<void> _syncPhoto(UserProfile value) async {
    final user = _auth.currentUser;
    final reference = value.photoUrl;
    // URL приватного фото лишається у Firestore. Для перегляду застосунок
    // передає Firebase-токен у Supabase, тому поле аватара в Auth очищаємо.
    final authPhoto =
        reference != null && _isPrivatePhoto?.call(reference) == true
        ? null
        : reference;
    if (_disposed ||
        profile?.photoUrl != value.photoUrl ||
        user?.uid != uid ||
        user?.photoUrl == authPhoto) {
      return;
    }
    try {
      await _auth.updatePhoto(authPhoto);
    } catch (error) {
      _onReadError(error);
    }
  }

  void _onReadError(Object error) {
    this.error = 'Не вдалося синхронізувати профіль.';
    if (!_disposed) notifyListeners();
  }

  // Послідовність важлива під час реєстрації, коли ім’я надходить другим оновленням.
  Future<void> _sync(AuthUser user) {
    _writes = _writes.then((_) async {
      if (_disposed || _auth.currentUser?.uid != uid) return;
      try {
        await _profiles.syncIdentity(
          user.displayName,
          user.email,
          user.photoUrl,
        );
        error = null;
        if (!_disposed) notifyListeners();
      } catch (error) {
        _onReadError(error);
      }
    });
    return _writes;
  }

  Future<void> retry() async {
    await _subscription.cancel();
    if (_disposed) return;
    error = null;
    _subscribe();
    final user = _auth.currentUser;
    if (user?.uid == uid) await _sync(user!);
  }

  Future<void> savePhoto(MediaFile? photo) => _profiles.savePhoto(photo);

  Future<void> saveName(String name) async {
    final user = _auth.currentUser;
    if (user?.uid != uid) throw StateError('Сеанс завершився.');
    await _auth.updateProfile(displayName: name, photoUrl: user!.photoUrl);
    await _sync(_auth.currentUser ?? user);
    if (error != null) throw StateError(error!);
  }

  Future<void> saveSettings(ReminderSettings settings) =>
      _profiles.saveSettings(settings);

  @override
  void dispose() {
    _disposed = true;
    unawaited(_identity.cancel());
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
