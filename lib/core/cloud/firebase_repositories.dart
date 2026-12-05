// Реалізації Firestore з ізоляцією за UID та атомарними змінами зв’язків.
import 'package:cloud_firestore/cloud_firestore.dart';

import '../pantry/pantry_models.dart';
import 'cloud_models.dart';
import 'cloud_repositories.dart';
import 'firestore_codec.dart';
import 'reminder_provider.dart' show remindersForStock;

typedef Document = DocumentSnapshot<Fields>;

class FirebaseUserData {
  FirebaseUserData(FirebaseFirestore firestore, String uid)
    : root = firestore.collection('users').doc(uid);
  final DocumentReference<Fields> root;

  FirebaseFirestore get db => root.firestore;
  CollectionReference<Fields> get pantries => root.collection('pantries');
  CollectionReference<Fields> get categories => root.collection('categories');
  CollectionReference<Fields> get items => root.collection('stock_items');
  CollectionReference<Fields> get reminders => root.collection('reminders');
  CollectionReference<Fields> get media => root.collection('media');

  // Метадані залишаються чергою видалення, доки Storage не підтвердить дію.
  void replacePhoto(Transaction tx, String? previous, MediaFile? next) {
    if (previous != null) {
      tx.update(media.doc(previous.split('/').last), {'pendingDelete': true});
    }
    if (next != null) tx.set(media.doc(next.id), encodeMedia(next));
  }

  void deleteStock(Transaction tx, Document doc) {
    replacePhoto(tx, doc.data()!['photoStoragePath'] as String?, null);
    for (final type in ReminderType.values) {
      tx.delete(reminders.doc('${doc.id}_${type.name}'));
    }
    tx.delete(doc.reference);
  }
}

abstract class _FirebaseCollection<T> implements EntityRepository<T> {
  _FirebaseCollection(this.collection, this.decode, this.encode, this.idOf);
  final CollectionReference<Fields> collection;
  final T Function(String, Fields) decode;

  T _decode(Document doc) => decode(doc.id, doc.data()!);
  final Fields Function(T) encode;
  final String Function(T) idOf;

  @override
  String newId() => collection.doc().id;

  @override
  Stream<List<T>> watch() => collection.snapshots().map(
    (snapshot) => snapshot.docs.map(_decode).toList(),
  );

  @override
  Future<List<T>> list() async =>
      (await collection.get()).docs.map(_decode).toList();

  @override
  Future<T?> get(String id) async {
    final doc = await collection.doc(id).get();
    return doc.exists ? _decode(doc) : null;
  }

  @override
  Future<void> create(T entity) => collection.doc(idOf(entity)).set({
    ...encode(entity),
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  @override
  Future<void> update(T entity) => collection.doc(idOf(entity)).update({
    ...encode(entity),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  @override
  Future<void> delete(String id) => collection.doc(id).delete();
}

class FirebasePantryRepository extends _FirebaseCollection<Pantry>
    implements PantryRepository {
  FirebasePantryRepository(this.data)
    : super(data.pantries, decodePantry, encodePantry, (value) => value.id);
  final FirebaseUserData data;

  @override
  Future<void> delete(String id) async {
    final ref = collection.doc(id);
    final exists = await data.db.runTransaction((tx) async {
      final document = await tx.get(ref);
      if (!document.exists) return false;
      if (document.data()!['deleting'] != true) {
        tx.update(ref, {
          'deleting': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return true;
    });
    if (!exists) return;
    // Прапорець блокує нові зв’язки. Невдалу операцію можна відновити
    // повторним видаленням; кожна порція атомарно прибирає залежні записи.
    final query = data.items.where('pantryId', isEqualTo: id).limit(80);
    while (true) {
      final matches = await query.get(const GetOptions(source: Source.server));
      if (matches.docs.isEmpty) break;
      await data.db.runTransaction((tx) async {
        final items = await Future.wait(
          matches.docs.map((doc) => tx.get(doc.reference)),
        );
        for (final doc in items) {
          if (doc.data()?['pantryId'] == id) data.deleteStock(tx, doc);
        }
      });
    }
    await ref.delete();
  }
}

class FirebaseCategoryRepository extends _FirebaseCollection<PantryCategory>
    implements CategoryRepository {
  FirebaseCategoryRepository(this.data)
    : super(
        data.categories,
        decodeCategory,
        encodeCategory,
        (value) => value.id,
      );
  final FirebaseUserData data;

  @override
  Future<void> delete(String id) => data.db.runTransaction((tx) async {
    final ref = collection.doc(id);
    if (!(await tx.get(ref)).exists) return;
    final used = await data.items
        .where('categoryId', isEqualTo: id)
        .limit(1)
        .get(const GetOptions(source: Source.server));
    if (used.docs.isNotEmpty) {
      throw StateError('Спершу перемістіть запаси з цієї категорії.');
    }
    tx.delete(ref);
  });
}

class FirebaseStockItemRepository extends _FirebaseCollection<StockItem>
    implements StockItemRepository {
  FirebaseStockItemRepository(this.data)
    : super(data.items, decodeStock, encodeStock, (value) => value.id);
  final FirebaseUserData data;

  @override
  Future<void> create(StockItem entity) => save(entity, creating: true);

  @override
  Future<void> update(StockItem entity) => save(entity, creating: false);

  @override
  Future<void> save(
    StockItem item, {
    required bool creating,
    double? originalQuantity,
    MediaFile? photo,
    bool removePhoto = false,
  }) => data.db.runTransaction((tx) async {
    final ref = collection.doc(item.id);
    final baseline = await tx.get(ref);
    if (baseline.exists == creating) {
      throw StateError('Стан запасу змінився. Відкрийте форму знову.');
    }
    final existing = baseline.exists
        ? decodeStock(baseline.id, baseline.data()!)
        : null;
    final pantry = data.pantries.doc(item.pantryId);
    final category = data.categories.doc(item.categoryId);
    final pantryDoc = await tx.get(pantry);
    if (!pantryDoc.exists ||
        pantryDoc.data()!['deleting'] == true ||
        !(await tx.get(category)).exists) {
      throw StateError('Оберіть наявну комору та категорію.');
    }
    // Якщо форму відкрили до паралельної зміни кількості, зберігаємо
    // актуальне значення або просимо оновити форму, коли користувач теж його змінив.
    final editedQuantity =
        originalQuantity != null && item.quantity != originalQuantity;
    if (editedQuantity &&
        existing != null &&
        existing.quantity != originalQuantity) {
      throw StateError('Кількість вже змінилася. Відкрийте форму знову.');
    }
    final values = encodeStock(item);
    if (originalQuantity != null && !editedQuantity && existing != null) {
      values.remove('quantity');
    }
    // Ревізії дають правилам Firestore перевірити посилання в межах транзакції.
    if (existing?.pantryId != item.pantryId) {
      tx.update(pantry, {'revision': FieldValue.increment(1)});
    }
    if (existing?.categoryId != item.categoryId) {
      tx.update(category, {'revision': FieldValue.increment(1)});
    }
    if (photo != null || removePhoto) {
      data.replacePhoto(tx, existing?.photoStoragePath, photo);
      values['photoUrl'] = photo?.downloadUrl;
      values['photoStoragePath'] = photo?.storagePath;
    } else if (creating) {
      values['photoUrl'] = null;
      values['photoStoragePath'] = null;
    }
    values['updatedAt'] = FieldValue.serverTimestamp();
    if (creating) {
      values['createdAt'] = FieldValue.serverTimestamp();
      values['shopping'] = false;
      tx.set(ref, values);
    } else {
      tx.update(ref, values);
    }
  });

  @override
  Future<void> changeQuantity(String id, double delta) =>
      data.db.runTransaction((tx) async {
        final ref = collection.doc(id);
        final doc = await tx.get(ref);
        if (!doc.exists) throw StateError('Запас видалено.');
        final quantity = (doc.data()!['quantity'] as num) + delta;
        if (!quantity.isFinite || quantity < 0) {
          throw StateError('Кількість має бути невід’ємним числом.');
        }
        tx.update(ref, {
          'quantity': quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  @override
  Future<void> setShopping(String id, bool selected) =>
      collection.doc(id).update({
        'shopping': selected,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> delete(String id) => data.db.runTransaction((tx) async {
    final doc = await tx.get(collection.doc(id));
    if (doc.exists) data.deleteStock(tx, doc);
  });
}

class FirebaseReminderRepository extends _FirebaseCollection<Reminder>
    implements ReminderRepository {
  FirebaseReminderRepository(this.data)
    : super(
        data.reminders,
        (_, values) => decodeReminder(values),
        encodeReminder,
        (value) => value.id,
      );
  final FirebaseUserData data;

  @override
  Future<void> reconcile(String itemId, ReminderType type) =>
      data.db.runTransaction((tx) async {
        // Стабільний ID залишає один документ на пару «запас і тип нагадування».
        final ref = collection.doc('${itemId}_${type.name}');
        final current = await tx.get(ref);
        final stock = await tx.get(data.items.doc(itemId));
        final profile = await tx.get(data.root);
        final wanted = stock.exists && profile.exists
            ? remindersForStock(
                decodeStock(stock.id, stock.data()!),
                decodeProfile(profile.id, profile.data()!).settings,
                DateTime.now(),
              ).where((value) => value.type == type).firstOrNull
            : null;
        if (wanted == null) {
          if (current.exists) tx.delete(ref);
        } else if (!current.exists) {
          tx.set(ref, {
            ...encodeReminder(wanted),
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else if (!decodeReminder(current.data()!).scheduledAt
            .isAtSameMomentAs(wanted.scheduledAt)) {
          tx.update(ref, {
            ...encodeReminder(wanted),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
}

class FirebaseMediaRepository extends _FirebaseCollection<MediaFile>
    implements MediaRepository {
  FirebaseMediaRepository(FirebaseUserData data)
    : super(data.media, decodeMedia, encodeMedia, (value) => value.id);

  @override
  Future<void> create(MediaFile entity) =>
      collection.doc(entity.id).set(encodeMedia(entity));

  @override
  Future<void> update(MediaFile entity) => collection
      .doc(entity.id)
      .update(encodeMedia(entity)..remove('uploadedAt'));
}

class FirebaseUserProfileRepository implements UserProfileRepository {
  FirebaseUserProfileRepository(this.data);
  final FirebaseUserData data;

  @override
  Stream<UserProfile?> watch() => data.root.snapshots().map(
    (doc) => doc.exists ? decodeProfile(doc.id, doc.data()!) : null,
  );

  @override
  Future<UserProfile?> get() async {
    final doc = await data.root.get();
    return doc.exists ? decodeProfile(doc.id, doc.data()!) : null;
  }

  @override
  Future<void> syncIdentity(String name, String email, String? authPhoto) =>
      data.db.runTransaction((tx) async {
        final doc = await tx.get(data.root);
        final current = doc.exists ? decodeProfile(doc.id, doc.data()!) : null;
        if (current == null) {
          tx.set(data.root, {
            'uid': data.root.id,
            'name': name,
            'email': email,
            'photoUrl': authPhoto,
            'photoStoragePath': null,
            'reminderSettings': encodeSettings(const ReminderSettings()),
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else if (current.name != name || current.email != email) {
          tx.update(data.root, {
            'name': name,
            'email': email,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

  @override
  Future<void> savePhoto(MediaFile? photo) =>
      data.db.runTransaction((tx) async {
        final doc = await tx.get(data.root);
        if (!doc.exists) throw StateError('Профіль ще завантажується.');
        data.replacePhoto(
          tx,
          decodeProfile(doc.id, doc.data()!).photoStoragePath,
          photo,
        );
        tx.update(data.root, {
          'photoUrl': photo?.downloadUrl,
          'photoStoragePath': photo?.storagePath,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  @override
  Future<void> saveSettings(ReminderSettings settings) => data.root.update({
    'reminderSettings': encodeSettings(settings),
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
