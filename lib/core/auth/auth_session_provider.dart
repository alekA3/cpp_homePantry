// Стан Firebase-сеансу, за яким застосунок перемикає екран входу й комору.
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'auth_repository.dart';

class AuthSessionProvider extends ChangeNotifier {
  AuthSessionProvider(AuthRepository repository)
    : user = repository.currentUser {
    // Спочатку показуємо відновлений сеанс, потім реагуємо на вхід,
    // вихід і зміни даних поточного користувача.
    _subscription = repository.userChanges.listen(
      (updatedUser) {
        user = updatedUser;
        error = null;
        notifyListeners();
      },
      onError: (Object streamError) {
        error = streamError;
        notifyListeners();
      },
    );
  }

  late final StreamSubscription<AuthUser?> _subscription;

  AuthUser? user;
  Object? error;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
