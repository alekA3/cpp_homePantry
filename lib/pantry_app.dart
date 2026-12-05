// Кореневий віджет, маршрути сеансу та збережені екрани входу й профілю.
import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/auth/auth_repository.dart';
import 'core/auth/auth_session_provider.dart';
import 'core/pantry/pantry_provider.dart';
import 'core/cloud/cloud_models.dart';
import 'core/cloud/firebase_environment.dart';
import 'core/cloud/firebase_session.dart';
import 'core/cloud/media_provider.dart';
import 'core/cloud/profile_provider.dart';
import 'core/widgets/photo_field.dart';
import 'core/validation/form_validators.dart';
import 'core/theme/app_colors.dart';
import 'core/widgets/app_button.dart';
import 'features/pantry/pantry_screens.dart';

part 'features/auth_screens.dart';
part 'features/home_screen.dart';
part 'features/profile_screen.dart';

const _appName = String.fromEnvironment(
  'APP_NAME',
  defaultValue: 'Домашня комора',
);

Future<void> _logAnalyticsEvent(String name) async {
  if (useFirebaseEmulators ||
      Firebase.apps.isEmpty ||
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows)) {
    return;
  }
  await FirebaseAnalytics.instance.logEvent(name: name);
}

Future<void> _showAppMessage(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: lightOlive,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: olive.withValues(alpha: 0.65)),
      ),
      title: Row(
        children: [
          const Icon(Icons.info_outline, color: olive),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Повідомлення',
              style: TextStyle(color: olive, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            tooltip: 'Закрити',
            onPressed: () => Navigator.of(dialogContext).pop(),
            icon: const Icon(Icons.close, color: olive),
          ),
        ],
      ),
      content: Text(message, style: const TextStyle(color: Colors.black87)),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: olive,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

class PantryApp extends StatelessWidget {
  PantryApp({
    super.key,
    AuthRepository? repository,
    this.pantryFactory,
    this.environment,
  }) : repository = repository ?? FirebaseAuthRepository();

  final AuthRepository repository;
  final PantryProvider Function()? pantryFactory;
  final FirebaseEnvironment? environment;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthSessionProvider(repository),
      child: MaterialApp(
        title: _appName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: pageColor,
          colorScheme: ColorScheme.fromSeed(seedColor: olive),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
          ),
        ),
        home: _AuthGate(
          repository: repository,
          pantryFactory: pantryFactory,
          environment: environment,
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate({
    required this.repository,
    this.pantryFactory,
    this.environment,
  });

  final AuthRepository repository;
  final PantryProvider Function()? pantryFactory;
  final FirebaseEnvironment? environment;

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthSessionProvider>(
      builder: (context, session, _) {
        if (session.error != null) {
          return Scaffold(
            body: Center(
              child: Text(
                'Не вдалося перевірити сеанс: ${_authErrorMessage(session.error!)}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final user = session.user;
        if (user == null) return LoginScreen(repository: repository);
        final home = HomeScreen(user: user, repository: repository);
        final factory = pantryFactory;
        if (factory != null) {
          return ChangeNotifierProvider(
            key: ValueKey(user.uid),
            create: (_) => factory(),
            child: home,
          );
        }
        return firebaseSession(
          user,
          repository,
          home,
          environment: environment,
        );
      },
    );
  }
}

String _authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-change-web-required' =>
        'Щоб змінити електронну пошту, відкрийте Web-версію застосунку.',
      'invalid-email' => 'Перевірте формат електронної пошти.',
      'user-not-found' => 'Акаунт із такою електронною поштою не знайдено.',
      'wrong-password' ||
      'invalid-credential' => 'Неправильна електронна пошта або пароль.',
      'email-already-in-use' => 'Акаунт із такою електронною поштою вже існує.',
      'weak-password' => 'Пароль має містити щонайменше 6 символів.',
      'too-many-requests' => 'Забагато спроб. Спробуйте пізніше.',
      'network-request-failed' => 'Перевірте підключення до інтернету.',
      'requires-recent-login' => 'Для цієї дії потрібно вийти й увійти знову.',
      'provider-already-linked' => 'Google уже під’єднано до цього акаунта.',
      'email-provider-already-linked' =>
        'Пароль для цього акаунта вже встановлено.',
      'google-provider-required' =>
        'Щоб встановити пароль, спершу увійдіть через Google.',
      'credential-already-in-use' =>
        'Цей Google-акаунт уже пов’язано з іншим користувачем.',
      'operation-not-allowed' =>
        'У Firebase Console не ввімкнено цей спосіб входу.',
      'unauthorized-domain' => 'Додайте адресу сайту до авторизованих доменів Firebase Authentication.',
      'popup-closed-by-user' => 'Вхід через Google скасовано.',
      'popup-blocked' => 'Дозвольте спливаючі вікна для входу через Google.',
      'operation-not-supported-in-this-environment' =>
        'Цей спосіб входу не підтримується в поточному середовищі.',
      'account-exists-with-different-credential' =>
        'Для цієї пошти вже є акаунт з іншим способом входу.',
      'email-provider-required' =>
        'Для цього акаунта пароль задається через Google.',
      'missing-google-token' =>
        'Не вдалося отримати токен Google. Перевірте налаштування OAuth.',
      'google-sign-in-failed' => 'Не вдалося увійти через Google. Перевірте налаштування OAuth і підпису застосунку.',
      'no-current-user' => 'Сеанс завершився. Увійдіть знову.',
      _ => 'Не вдалося виконати дію. Спробуйте ще раз.',
    };
  }
  return 'Не вдалося виконати дію. Перевірте інтернет і спробуйте ще раз.';
}

String _passwordResetErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-email' ||
      'missing-email' => 'Перевірте адресу електронної пошти.',
      'user-not-found' => 'Для цієї адреси не знайдено акаунт із паролем. Якщо ви реєструвалися через Google, увійдіть через Google і встановіть пароль у профілі.',
      'operation-not-allowed' => 'У Firebase вимкнено вхід електронною поштою та паролем. Увімкніть Email/Password у проєкті homepantry-f22f4.',
      'too-many-requests' || 'quota-exceeded' =>
        'Firebase тимчасово обмежив надсилання листів. Спробуйте пізніше.',
      'network-request-failed' => 'Не вдалося зв’язатися з Firebase. Перевірте інтернет і спробуйте ще раз.',
      _ => 'Firebase не зміг надіслати лист. Перевірте налаштування Email/Password у проєкті homepantry-f22f4 і спробуйте ще раз.',
    };
  }
  return 'Не вдалося зв’язатися з Firebase. Перевірте інтернет і спробуйте ще раз.';
}
