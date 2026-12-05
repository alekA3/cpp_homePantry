// Збирання репозиторіїв і менеджерів стану для одного сеансу.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../auth/auth_repository.dart';
import '../pantry/pantry_provider.dart';
import 'firebase_environment.dart';
import 'firebase_repositories.dart';
import 'firebase_storage_repository.dart';
import 'media_provider.dart';
import 'profile_provider.dart';
import 'reminder_provider.dart';

Widget firebaseSession(
  AuthUser user,
  AuthRepository auth,
  Widget child, {
  FirebaseEnvironment? environment,
}) {
  final repositories = FirebaseUserData(
    environment?.firestore ?? FirebaseFirestore.instance,
    user.uid,
  );
  final privatePhotos = environment?.photoStorage;
  final firebasePhotos = FirebaseStorageRepository(
    environment?.storage ?? FirebaseStorage.instance,
  );
  return MultiProvider(
    // Зміна UID перебудовує дерево провайдерів і закриває підписки старого сеансу.
    key: ValueKey(user.uid),
    providers: [
      ChangeNotifierProvider(
        create: (_) => PantryProvider.cloud(
          pantries: FirebasePantryRepository(repositories),
          categories: FirebaseCategoryRepository(repositories),
          items: FirebaseStockItemRepository(repositories),
        ),
      ),
      ChangeNotifierProvider(
        lazy: false,
        create: (_) => ProfileProvider(
          FirebaseUserProfileRepository(repositories),
          auth,
          user.uid,
          isPrivatePhoto: privatePhotos?.ownsReference,
        ),
      ),
      ChangeNotifierProvider(
        lazy: false,
        create: (_) => MediaProvider(
          user.uid,
          FirebaseMediaRepository(repositories),
          privatePhotos ?? firebasePhotos,
          // Збережені раніше фото треба видаляти зі сховища, де вони були створені.
          legacyStorage: privatePhotos == null ? null : firebasePhotos,
        ),
      ),
      ChangeNotifierProxyProvider2<
        PantryProvider,
        ProfileProvider,
        ReminderProvider
      >(
        lazy: false,
        create: (_) =>
            ReminderProvider(FirebaseReminderRepository(repositories)),
        update: (_, pantry, profile, reminder) => reminder!
          ..refresh(
            pantry.items,
            pantry.isReady ? profile.profile?.settings : null,
          ),
      ),
    ],
    child: child,
  );
}
