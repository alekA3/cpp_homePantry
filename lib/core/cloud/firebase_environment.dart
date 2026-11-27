// Підключення наявного проєкту або ізольованих локальних емуляторів.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../firebase_options.dart';
import 'supabase_storage_repository.dart';

const useFirebaseEmulators = bool.fromEnvironment('FIREBASE_EMULATORS');
const _demoProject = 'demo-home-pantry';
const _emulatorHost = '127.0.0.1';

class FirebaseEnvironment {
  const FirebaseEnvironment(
    this.auth,
    this.firestore,
    this.storage, {
    this.photoStorage,
  });
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final FirebaseStorage storage;
  final SupabaseStorageRepository? photoStorage;

  static Future<FirebaseEnvironment> initialize() async {
    if (!useFirebaseEmulators) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final firestore = FirebaseFirestore.instance;
      // Хмарні списки користуються кешем сеансу без тривалого кешу на диску.
      firestore.settings = const Settings(persistenceEnabled: false);
      return FirebaseEnvironment(
        FirebaseAuth.instance,
        firestore,
        FirebaseStorage.instance,
        photoStorage: SupabaseStorageRepository(FirebaseAuth.instance),
      );
    }

    final app = await Firebase.initializeApp(demoProjectId: _demoProject);
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator(_emulatorHost, 9099);
    final firestore = FirebaseFirestore.instanceFor(app: app);
    firestore.settings = const Settings(persistenceEnabled: false);
    firestore.useFirestoreEmulator(_emulatorHost, 8080);
    final storage = FirebaseStorage.instanceFor(
      app: app,
      bucket: 'gs://$_demoProject.appspot.com',
    );
    await storage.useStorageEmulator(_emulatorHost, 9199);
    return FirebaseEnvironment(auth, firestore, storage);
  }
}
