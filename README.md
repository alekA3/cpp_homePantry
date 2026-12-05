# home_pantry

A new Flutter project.

## Лабораторна робота №3

Реалізовані екрани, приклади коду керування станом і скриншоти:
[звіт до лабораторної роботи №3](docs/lab3_report.md).

## Лабораторна робота №7 (Web)

Web відповідає вимозі NFR-01 зі специфікації лабораторної №2. Обидві конфігурації використовують Firebase-проєкт `homepantry-f22f4`. Flutter читає параметри під час компіляції через `--dart-define-from-file`.

| Параметр | `config/web/dev.json` | `config/web/prod.json` |
| --- | --- | --- |
| `APP_NAME` (назва на екрані входу та у вкладці браузера) | Домашня комора [DEV] | Домашня комора |
| `FIREBASE_EMULATORS` (використання локальних емуляторів Firebase) | `false` | `false` |

Запустіть обидві конфігурації в окремих терміналах. Відкрийте екран входу й порівняйте назви.

```powershell
flutter pub get
flutter run -d chrome --web-port=7357 --dart-define-from-file=config/web/dev.json
flutter run -d chrome --web-port=7358 --dart-define-from-file=config/web/prod.json
```

Production-збірка для Hosting створюється в `build/web`.

```powershell
flutter build web --release --dart-define-from-file=config/web/prod.json
```

### GitHub Actions і Firebase Hosting

Після push або pull request до `development` чи `main` workflow [Flutter Web CI/CD](.github/workflows/web-hosting.yml) отримує вихідний код, встановлює Flutter 3.47.4 і залежності, запускає `flutter analyze` та `flutter test`, збирає `prod` і зберігає артефакт `home-pantry-web-prod`. Після успішної збірки на `main` унаслідок push або ручного запуску окреме завдання публікує цей артефакт у канал `live` Firebase Hosting.

1. Перевірте наявність стандартного сайту в розділі **Hosting** проєкту `homepantry-f22f4`. Якщо його ще немає, увімкніть Hosting у Firebase Console. Каталог `build/web` і перенаправлення маршрутів уже задані у `firebase.json`. [Firebase Hosting](https://console.firebase.google.com/project/homepantry-f22f4/hosting)
2. У Google Cloud Console для того самого проєкту створіть окремий сервісний акаунт для GitHub Actions. Надайте ролі **Firebase Hosting Admin** (`roles/firebasehosting.admin`) і **API Keys Viewer** (`roles/serviceusage.apiKeysViewer`). Створіть для акаунта ключ типу JSON. [Інструкція Firebase щодо сервісного акаунта](https://github.com/FirebaseExtended/action-hosting-deploy/blob/main/docs/service-account.md)
3. У GitHub відкрийте **Settings → Secrets and variables → Actions → New repository secret**. Створіть секрет `FIREBASE_SERVICE_ACCOUNT_HOMEPANTRY_F22F4` і вставте весь вміст JSON як значення. Зберігайте ключ лише в GitHub Secrets для цього workflow. [Налаштування GitHub Actions Secrets](https://github.com/alekA3/cpp_homePantry/settings/secrets/actions)
4. Закомітьте файли лабораторної №7 командами нижче. Перевірте збірку в **Actions**, відкрийте pull request із `development` у `main` і злийте його після успішних перевірок. Push у `main` запустить публікацію. Для повторного ручного запуску виберіть `main` у меню **Run workflow**. [Запуски workflow](https://github.com/alekA3/cpp_homePantry/actions)

   ```powershell
   git add .github/workflows/web-hosting.yml config/web firebase.json lib/pantry_app.dart lib/features/auth_screens.dart README.md
   git commit -m "Lab 7: configure Flutter Web environments and CI/CD"
   git push origin development
   ```

5. Відкрийте адресу **Hosting URL** із журналу успішного запуску. Перевірте назву «Домашня комора» та вхід тестовим акаунтом. Якщо Google-вхід повідомляє `auth/unauthorized-domain`, перевірте домен сайту в **Firebase Authentication → Settings → Authorized domains**. [Налаштування Firebase Authentication](https://console.firebase.google.com/project/homepantry-f22f4/authentication/settings)

### Що додати у звіт

- Укажіть вибір Web за NFR-01, додайте таблицю параметрів, дві команди `flutter run` і два знімки екрана входу з назвами для `dev` та `prod`.
- Додайте посилання на репозиторій і workflow, коротко опишіть його тригери, перевірки та команду складання `prod`. Укажіть каталог `build/web`, артефакт `home-pantry-web-prod` і цільовий канал `live`.
- Після публікації додайте посилання на успішний запуск GitHub Actions, знімок успішних завдань збірки й публікації та знімок застосунку на Hosting із видимою адресою. Зафіксуйте результат входу тестовим акаунтом.
- У чернетці звіту №7 замініть матеріал і висновки з лабораторної №6 на результати цієї роботи. За методичкою звіт містить титульний аркуш, тему, мету, постановку завдання, отримані результати й висновки. Формат А4, книжкова орієнтація, поля 2 см, шрифт 14 пт, міжрядковий інтервал 1,25, абзацний відступ 1 см, інтервали до і після абзацу 0. Основний текст вирівнюється по ширині, заголовки розміщуються по центру й виділяються жирним. Номер на титульному аркуші не показується.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Web error reporting

Flutter Web uses Sentry for error reporting because Firebase Crashlytics does
not support web. The Sentry project DSN is configured as the default in
`lib/main.dart`. To use a different Sentry project, override it at build or run
time:

```powershell
flutter run -d chrome --dart-define=SENTRY_DSN=YOUR_SENTRY_DSN
flutter build web --dart-define=SENTRY_DSN=YOUR_SENTRY_DSN
```

The DSN is a public client identifier; do not put Sentry auth tokens or other
secrets in the app.

## Firebase Authentication

The app uses Firebase Authentication for email/password registration, sign-in,
password-reset email, profile updates, password changes, sign-out, and restoring
the current session. Users who first signed in with Google can set a password
from their profile; this links email/password to the same Firebase account so
they can continue signing in with either method. The app is currently connected
to Firebase project `homepantry-f22f4`. In Firebase Console, enable
**Email/Password** and **Google** under **Authentication → Sign-in method**.
Check the **Password reset** email template under **Authentication → Templates**.
Add the web host (for example, `localhost`) under
**Authentication → Settings → Authorized domains** for Google popup sign-in.
After requesting a reset, check Gmail's Spam and Promotions folders. Firebase
may return a generic success for addresses without an email/password account
when email-enumeration protection is enabled; Google-only users must first set
a password from their signed-in profile.

Google sign-in on Android additionally requires the app's SHA-1/SHA-256 signing
fingerprints and a web OAuth client. The current `android/app/google-services.json`
has no OAuth clients; after enabling Google, download the updated file from
Firebase Console and replace it. For iOS/macOS, add the Google client ID and
reversed client ID from `GoogleService-Info.plist` to the platform's URL scheme
configuration as described by the `google_sign_in` platform setup guide.

Registration names accept English and Ukrainian letters, spaces, apostrophes,
and hyphens. Profile photos may be set to an HTTPS image URL. Password changes
for email/password accounts ask for the current password and reauthenticate;
Google-only accounts can link an email/password credential from their profile.
