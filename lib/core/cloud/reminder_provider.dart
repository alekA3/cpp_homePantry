// Нагадування з поточних запасів та синхронізація їхньої проєкції у Firestore.
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../pantry/pantry_models.dart';
import 'cloud_models.dart';
import 'cloud_repositories.dart';

List<Reminder> remindersForStock(
  StockItem item,
  ReminderSettings settings,
  DateTime now,
) {
  final days = item.daysUntilExpiration(now);
  final expiration = item.expirationDate;
  final due = expiration == null
      ? null
      : DateTime.utc(expiration.year, expiration.month, expiration.day);
  return [
    if (settings.expiration && due != null && days != null && days <= 7)
      Reminder(
        stockItemId: item.id,
        type: days < 0 ? ReminderType.expired : ReminderType.expiring,
        scheduledAt: days < 0
            ? due.add(const Duration(days: 1))
            : due.subtract(const Duration(days: 7)),
      ),
    if (settings.lowStock && item.isLowStock)
      Reminder(
        stockItemId: item.id,
        type: ReminderType.lowStock,
        scheduledAt: item.updatedAt,
      ),
  ];
}

class ReminderProvider extends ChangeNotifier {
  ReminderProvider(this._repository) {
    _subscription = _repository.watch().listen((values) {
      _saved = {for (final value in values) value.id: value};
      _received = true;
      unawaited(_sync());
    }, onError: (Object error) => _setError());
    _retry = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_sync()),
    );
  }

  final ReminderRepository _repository;
  late final StreamSubscription<List<Reminder>> _subscription;
  late final Timer _retry;
  Map<String, Reminder> _saved = {};
  Map<String, Reminder> _wanted = {};
  bool _ready = false;
  bool _received = false;
  bool _syncing = false;
  bool _disposed = false;
  String? error;

  // Інтерфейс показує розраховані нагадування, поки Firestore зберігає зміни.
  List<Reminder> get reminders => List.unmodifiable(_wanted.values);

  void refresh(List<StockItem> items, ReminderSettings? settings) {
    _ready = settings != null;
    if (settings == null) return;
    final now = DateTime.now();
    _wanted = {
      for (final item in items)
        for (final reminder in remindersForStock(item, settings, now))
          reminder.id: reminder,
    };
    // ProxyProvider може передавати знімки під час побудови дерева.
    unawaited(
      Future<void>.microtask(() {
        if (_disposed) return;
        notifyListeners();
        unawaited(_sync());
      }),
    );
  }

  bool _same(Reminder? first, Reminder second) =>
      first != null && first.scheduledAt.isAtSameMomentAs(second.scheduledAt);

  Future<void> _sync() async {
    if (!_ready || !_received || _syncing || _disposed) return;
    _syncing = true;
    try {
      final wanted = _wanted;
      final saved = _saved;
      // Синхронізуємо лише нові, змінені або вже неактуальні нагадування.
      final changes = <(String, ReminderType)>{
        for (final value in wanted.values)
          if (!_same(saved[value.id], value)) (value.stockItemId, value.type),
        for (final value in saved.values)
          if (!wanted.containsKey(value.id)) (value.stockItemId, value.type),
      };
      for (final (itemId, type) in changes) {
        if (_disposed || !_ready) return;
        await _repository.reconcile(itemId, type);
      }
      if (error != null) {
        error = null;
        if (!_disposed) notifyListeners();
      }
    } catch (_) {
      _setError();
    } finally {
      _syncing = false;
    }
  }

  void _setError() {
    error = 'Не вдалося синхронізувати нагадування.';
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
