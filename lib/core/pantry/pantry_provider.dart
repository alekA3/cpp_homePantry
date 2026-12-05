// Реактивний стан запасів. Явно передане локальне сховище читає формат №5.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../cloud/cloud_models.dart';
import '../cloud/cloud_repositories.dart';
import 'pantry_models.dart';
import 'pantry_storage.dart';

enum StockFilter { all, expiring, expired, lowStock }

enum StockSort { name, expiration, quantity }

class PantryProvider extends ChangeNotifier {
  PantryProvider({required PantryStorage storage}) : this._local(storage);

  PantryProvider._local(this._storage)
    : _cloudPantries = null,
      _cloudCategories = null,
      _cloudItems = null {
    _pantries = _createDemoPantries();
    _categories = _createDemoCategories();
    _items = _createDemoItems(_pantries);
    initialized = _initialize();
  }

  PantryProvider.cloud({
    required PantryRepository pantries,
    required CategoryRepository categories,
    required StockItemRepository items,
  }) : _storage = null,
       _cloudPantries = pantries,
       _cloudCategories = categories,
       _cloudItems = items {
    initialized = load();
    // Після зміни дня терміни придатності треба перерахувати навіть без змін у базі.
    _calendarTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final today = _today();
      if (_day != today) {
        _day = today;
        notifyListeners();
      }
    });
  }

  final PantryStorage? _storage;
  final PantryRepository? _cloudPantries;
  final CategoryRepository? _cloudCategories;
  final StockItemRepository? _cloudItems;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final _errors = <String, Object>{};
  final _loaded = <String>{};
  Timer? _calendarTimer;
  DateTime _day = _today();
  bool _disposed = false;
  int _loadGeneration = 0;
  late Future<void> initialized;
  List<Pantry> _pantries = [];
  List<PantryCategory> _categories = [];
  List<StockItem> _items = [];
  String? _storageError;
  int _nextId = 1;

  List<Pantry> get pantries => List.unmodifiable(_pantries);
  List<PantryCategory> get categories => List.unmodifiable(_categories);
  List<StockItem> get items => List.unmodifiable(_items);
  String? get storageError => _errors.isEmpty
      ? _storageError
      : 'Не вдалося завантажити дані: ${_errors.keys.join(', ')}.';
  bool get isLoading => _cloudItems != null && _loaded.length < 3;
  bool get isReady => !isLoading && _errors.isEmpty;

  // Кожна підписка має окремий стан. Повтор після збою перечитує всі списки.
  Future<void> load() async {
    final items = _cloudItems;
    if (items == null || _disposed) return;
    final generation = ++_loadGeneration;
    final existing = [..._subscriptions];
    _subscriptions.clear();
    _errors.clear();
    _loaded.clear();
    if (existing.isNotEmpty) notifyListeners();
    await Future.wait(existing.map((subscription) => subscription.cancel()));
    // Поки скасовували старі підписки, міг початися новий виклик load().
    if (_disposed || generation != _loadGeneration) return;

    Future<void> subscribe<T>(
      String label,
      Stream<List<T>> source,
      void Function(List<T>) set,
    ) {
      final first = Completer<void>();
      _subscriptions.add(
        source.listen(
          (values) {
            set(values);
            _loaded.add(label);
            _errors.remove(label);
            if (!first.isCompleted) first.complete();
            notifyListeners();
          },
          onError: (Object error) {
            _errors[label] = error;
            if (!first.isCompleted) first.complete();
            notifyListeners();
          },
          onDone: () {
            if (!first.isCompleted) first.complete();
          },
        ),
      );
      return first.future;
    }

    await Future.wait([
      subscribe(
        'комори',
        _cloudPantries!.watch(),
        (values) => _pantries = values,
      ),
      subscribe(
        'категорії',
        _cloudCategories!.watch(),
        (values) => _categories = values,
      ),
      subscribe('запаси', items.watch(), (values) => _items = values),
    ]);
  }

  @override
  void dispose() {
    _disposed = true;
    _calendarTimer?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final saved = await _storage!.read();
      if (saved != null) {
        final data = jsonDecode(saved) as Map<String, Object?>;
        final loadedPantries = (data['pantries']! as List<Object?>)
            .map((value) => Pantry.fromJson(value! as Map<String, Object?>))
            .toList();
        final loadedCategories = (data['categories']! as List<Object?>)
            .map(
              (value) =>
                  PantryCategory.fromJson(value! as Map<String, Object?>),
            )
            .toList();
        final loadedItems = (data['items']! as List<Object?>)
            .map((value) => StockItem.fromJson(value! as Map<String, Object?>))
            .toList();
        _pantries = loadedPantries;
        _categories = loadedCategories;
        _items = loadedItems;
      } else {
        await _persist(_pantries, _categories, _items);
      }
      _storageError = null;
    } catch (error) {
      _storageError = 'Не вдалося завантажити локальні дані: $error';
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _persist(
    List<Pantry> pantries,
    List<PantryCategory> categories,
    List<StockItem> items,
  ) async {
    final data = jsonEncode({
      'pantries': pantries.map((pantry) => pantry.toJson()).toList(),
      'categories': categories.map((category) => category.toJson()).toList(),
      'items': items.map((item) => item.toJson()).toList(),
    });
    await _storage!.write(data);
  }

  Future<void> _commit({
    required List<Pantry> pantries,
    required List<PantryCategory> categories,
    required List<StockItem> items,
  }) async {
    try {
      await _persist(pantries, categories, items);
    } catch (error) {
      _storageError = 'Не вдалося зберегти зміни: $error';
      notifyListeners();
      rethrow;
    }
    _pantries = pantries;
    _categories = categories;
    _items = items;
    _storageError = null;
    notifyListeners();
  }

  Pantry pantryById(String id) =>
      _pantries.firstWhere((pantry) => pantry.id == id);

  StockItem itemById(String id) => _items.firstWhere((item) => item.id == id);

  PantryCategory categoryById(String id) =>
      _categories.firstWhere((category) => category.id == id);

  List<StockItem> filteredItems({
    String? pantryId,
    String? categoryId,
    String query = '',
    StockFilter filter = StockFilter.all,
    StockSort sort = StockSort.name,
    bool descending = false,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final result = _items.where((item) {
      if (pantryId != null && item.pantryId != pantryId) return false;
      if (categoryId != null && item.categoryId != categoryId) return false;
      if (normalizedQuery.isNotEmpty &&
          !item.name.toLowerCase().contains(normalizedQuery) &&
          !item.brand.toLowerCase().contains(normalizedQuery)) {
        return false;
      }
      return switch (filter) {
        StockFilter.all => true,
        StockFilter.expiring => item.isExpiringSoon,
        StockFilter.expired => item.isExpired,
        StockFilter.lowStock => item.isLowStock,
      };
    }).toList();

    int compare(StockItem first, StockItem second) {
      return switch (sort) {
        StockSort.name => first.name.toLowerCase().compareTo(
          second.name.toLowerCase(),
        ),
        StockSort.expiration =>
          (first.expirationDate ?? DateTime(9999)).compareTo(
            second.expirationDate ?? DateTime(9999),
          ),
        StockSort.quantity => first.quantity.compareTo(second.quantity),
      };
    }

    result.sort((first, second) {
      final comparison = compare(first, second);
      return descending ? -comparison : comparison;
    });
    return result;
  }

  Future<void> savePantry({
    String? id,
    required String name,
    required String description,
  }) async {
    if (name.trim().isEmpty) throw ArgumentError('Введіть назву комори.');
    final cloud = _cloudPantries;
    final pantry = Pantry(
      id: id ?? cloud?.newId() ?? _id('pantry'),
      name: name.trim(),
      description: description.trim(),
      createdAt:
          _pantries.where((value) => value.id == id).firstOrNull?.createdAt ??
          DateTime.now(),
    );
    if (cloud != null) {
      return id == null ? cloud.create(pantry) : cloud.update(pantry);
    }
    final updated = [..._pantries];
    final existingIndex = updated.indexWhere((value) => value.id == pantry.id);
    if (existingIndex < 0) {
      updated.add(pantry);
    } else {
      updated[existingIndex] = pantry;
    }
    await _commit(pantries: updated, categories: _categories, items: _items);
  }

  Future<void> deletePantry(String id) async {
    final cloud = _cloudPantries;
    if (cloud != null) return cloud.delete(id);
    if (_pantries.length == 1) {
      throw StateError('У застосунку має залишитися хоча б одна комора.');
    }
    final pantries = _pantries.where((pantry) => pantry.id != id).toList();
    final items = _items.where((item) => item.pantryId != id).toList();
    await _commit(pantries: pantries, categories: _categories, items: items);
  }

  Future<void> saveCategory({String? id, required String name}) async {
    if (name.trim().isEmpty) throw ArgumentError('Введіть назву категорії.');
    final cloud = _cloudCategories;
    final category = PantryCategory(
      id: id ?? cloud?.newId() ?? _id('category'),
      name: name.trim(),
    );
    if (cloud != null) {
      return id == null ? cloud.create(category) : cloud.update(category);
    }
    final updated = [..._categories];
    final index = updated.indexWhere((value) => value.id == category.id);
    if (index < 0) {
      updated.add(category);
    } else {
      updated[index] = category;
    }
    await _commit(pantries: _pantries, categories: updated, items: _items);
  }

  Future<void> deleteCategory(String id) async {
    final cloud = _cloudCategories;
    if (cloud != null) return cloud.delete(id);
    if (_items.any((item) => item.categoryId == id)) {
      throw StateError('Спершу перемістіть запаси з цієї категорії.');
    }
    final categories = _categories
        .where((category) => category.id != id)
        .toList();
    await _commit(pantries: _pantries, categories: categories, items: _items);
  }

  Future<void> saveItem({
    String? id,
    String? newId,
    double? originalQuantity,
    MediaFile? photo,
    bool removePhoto = false,
    required String pantryId,
    required String name,
    required String categoryId,
    required String brand,
    required double quantity,
    required String unit,
    required double minimumQuantity,
    required DateTime? expirationDate,
    required String notes,
  }) async {
    if (name.trim().isEmpty ||
        unit.trim().isEmpty ||
        pantryId.isEmpty ||
        categoryId.isEmpty ||
        !quantity.isFinite ||
        !minimumQuantity.isFinite ||
        quantity < 0 ||
        minimumQuantity < 0) {
      throw ArgumentError('Перевірте обов’язкові поля та кількості.');
    }
    final cloud = _cloudItems;
    final existing = _items.where((value) => value.id == id).firstOrNull;
    final now = DateTime.now();
    final item = StockItem(
      id: id ?? newId ?? newItemId(),
      pantryId: pantryId,
      name: name.trim(),
      categoryId: categoryId,
      brand: brand.trim(),
      quantity: quantity,
      unit: unit,
      minimumQuantity: minimumQuantity,
      expirationDate: expirationDate,
      notes: notes.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    if (cloud != null) {
      return cloud.save(
        item,
        creating: id == null,
        originalQuantity: originalQuantity,
        photo: photo,
        removePhoto: removePhoto,
      );
    }
    final updated = [..._items];
    final index = updated.indexWhere((value) => value.id == item.id);
    if (index < 0) {
      updated.add(item);
    } else {
      updated[index] = item;
    }
    await _commit(pantries: _pantries, categories: _categories, items: updated);
  }

  Future<void> changeQuantity(String id, double delta) async {
    final cloud = _cloudItems;
    if (cloud != null) return cloud.changeQuantity(id, delta);
    final existing = itemById(id);
    final quantity = existing.quantity + delta;
    if (!quantity.isFinite || quantity < 0) {
      throw StateError('Кількість не може бути меншою за нуль.');
    }
    final updatedItem = StockItem(
      id: existing.id,
      pantryId: existing.pantryId,
      name: existing.name,
      categoryId: existing.categoryId,
      brand: existing.brand,
      quantity: quantity,
      unit: existing.unit,
      minimumQuantity: existing.minimumQuantity,
      expirationDate: existing.expirationDate,
      notes: existing.notes,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
    final updated = [..._items]
      ..[_items.indexWhere((item) => item.id == id)] = updatedItem;
    await _commit(pantries: _pantries, categories: _categories, items: updated);
  }

  Future<void> deleteItem(String id) async {
    final cloud = _cloudItems;
    if (cloud != null) return cloud.delete(id);
    final items = _items.where((item) => item.id != id).toList();
    await _commit(pantries: _pantries, categories: _categories, items: items);
  }

  String newItemId() => _cloudItems?.newId() ?? _id('stock');

  bool get usesCloud => _cloudItems != null;

  Future<void> setShopping(String id, bool selected) async {
    await _cloudItems?.setShopping(id, selected);
  }

  String _id(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static List<Pantry> _createDemoPantries() {
    final now = DateTime.now();
    return [
      Pantry(
        id: 'main-pantry',
        name: 'Основна комора',
        description: 'На кухні для продуктів і щоденних запасів.',
        createdAt: now.subtract(const Duration(days: 120)),
      ),
      Pantry(
        id: 'utility-pantry',
        name: 'Комора 2',
        description: 'Побутові речі та запас у підвалі.',
        createdAt: now.subtract(const Duration(days: 48)),
      ),
    ];
  }

  static List<PantryCategory> _createDemoCategories() => const [
    PantryCategory(id: 'food', name: 'Продукти'),
    PantryCategory(id: 'water', name: 'Вода'),
    PantryCategory(id: 'first-aid', name: 'Аптечка'),
    PantryCategory(id: 'lighting', name: 'Освітлення'),
    PantryCategory(id: 'power', name: 'Електроживлення'),
    PantryCategory(id: 'batteries', name: 'Батарейки та акумулятори'),
    PantryCategory(id: 'hygiene', name: 'Гігієна'),
    PantryCategory(id: 'household', name: 'Господарські товари'),
    PantryCategory(id: 'other', name: 'Інше'),
  ];

  static List<StockItem> _createDemoItems(List<Pantry> pantries) {
    final now = DateTime.now();
    StockItem item({
      required String id,
      required String pantryId,
      required String name,
      required String category,
      required double quantity,
      required String unit,
      required double minimum,
      int? expirationDays,
      String brand = '',
      String notes = '',
    }) => StockItem(
      id: id,
      pantryId: pantryId,
      name: name,
      categoryId: category,
      brand: brand,
      quantity: quantity,
      unit: unit,
      minimumQuantity: minimum,
      expirationDate: expirationDays == null
          ? null
          : DateTime(now.year, now.month, now.day + expirationDays),
      notes: notes,
      createdAt: now.subtract(const Duration(days: 18)),
      updatedAt: now,
    );

    return [
      item(
        id: 'rice',
        pantryId: pantries[0].id,
        name: 'Рис жасмин',
        category: 'food',
        quantity: 5,
        unit: 'кг',
        minimum: 1,
        expirationDays: 220,
        brand: 'Добрий урожай',
      ),
      item(
        id: 'milk',
        pantryId: pantries[0].id,
        name: 'Молоко 2.5%',
        category: 'food',
        quantity: 0.5,
        unit: 'л',
        minimum: 1,
        expirationDays: 3,
        brand: 'Молокія',
        notes: 'Зберігати в холодильнику.',
      ),
      item(
        id: 'yogurt',
        pantryId: pantries[0].id,
        name: 'Йогурт натуральний',
        category: 'food',
        quantity: 2,
        unit: 'шт',
        minimum: 2,
        expirationDays: -2,
        brand: 'Галичина',
      ),
      item(
        id: 'buckwheat',
        pantryId: pantries[0].id,
        name: 'Гречка',
        category: 'food',
        quantity: 3,
        unit: 'кг',
        minimum: 1,
        expirationDays: 180,
      ),
      item(
        id: 'water',
        pantryId: pantries[0].id,
        name: 'Вода питна',
        category: 'water',
        quantity: 2,
        unit: 'пляш.',
        minimum: 6,
        expirationDays: 300,
      ),
      item(
        id: 'first-aid',
        pantryId: pantries[1].id,
        name: 'Аптечка базова',
        category: 'first-aid',
        quantity: 1,
        unit: 'набір',
        minimum: 1,
        expirationDays: 170,
      ),
      item(
        id: 'flashlight',
        pantryId: pantries[1].id,
        name: 'Ліхтарик LED',
        category: 'lighting',
        quantity: 2,
        unit: 'шт',
        minimum: 1,
        brand: 'LightPro',
        notes: 'Заряджати раз на три місяці.',
      ),
      item(
        id: 'batteries',
        pantryId: pantries[1].id,
        name: 'Батарейки AA',
        category: 'batteries',
        quantity: 12,
        unit: 'шт',
        minimum: 8,
        expirationDays: 520,
      ),
      item(
        id: 'powerbank',
        pantryId: pantries[1].id,
        name: 'Павербанк 20000 мА·год',
        category: 'power',
        quantity: 1,
        unit: 'шт',
        minimum: 1,
        brand: 'PowerGo',
        notes: 'Заряд акумулятора перевірено.',
      ),
    ];
  }
}
