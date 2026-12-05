// Ініціалізація Firebase, Crashlytics, Sentry та запуск застосунку.
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'core/auth/auth_repository.dart';
import 'core/cloud/firebase_environment.dart';
import 'pantry_app.dart';

export 'pantry_app.dart';

const String _sentryDsn = String.fromEnvironment(
  'SENTRY_DSN',
  defaultValue: 'https://88d2eeb55c4ac11e2b5507b7617756b2@o4512357863718912.ingest.de.sentry.io/4512357889146960',
);

Future<void> main() async {
  Future<void> startApp() async {
    WidgetsFlutterBinding.ensureInitialized();
    final environment = await FirebaseEnvironment.initialize();

    if (!useFirebaseEmulators && _supportsCrashlytics) {
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }

    runApp(
      PantryApp(
        repository: FirebaseAuthRepository(auth: environment.auth),
        environment: environment,
      ),
    );
  }

  if (!useFirebaseEmulators && kIsWeb && _sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) => options.dsn = _sentryDsn,
      appRunner: startApp,
    );
    return;
  }

  await startApp();
}

bool get _supportsCrashlytics =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);
