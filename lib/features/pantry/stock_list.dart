// Запаси, пошук, фільтрація й сортування.
part of 'pantry_screens.dart';

class StockListScreen extends StatefulWidget {
  const StockListScreen({super.key, this.pantryId});

  final String? pantryId;

  @override
  State<StockListScreen> createState() => _StockListScreenState();
}

class _StockListScreenState extends State<StockListScreen> {
  final _searchController = TextEditingController();
  String? _categoryId;
  StockFilter _filter = StockFilter.all;
  StockSort _sort = StockSort.name;
  bool _descending = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final selectedPantry = widget.pantryId == null
        ? null
        : provider.pantries
              .where((pantry) => pantry.id == widget.pantryId)
              .firstOrNull;
    final items = provider.filteredItems(
      pantryId: widget.pantryId,
      categoryId: provider.categories.any((value) => value.id == _categoryId)
          ? _categoryId
          : null,
      query: _searchController.text,
      filter: _filter,
      sort: _sort,
      descending: _descending,
    );
    if (widget.pantryId != null && selectedPantry == null) {
      return const Center(child: Text('Комора видалена або недоступна.'));
    }
    final title = selectedPantry?.name ?? 'Усі запаси';

    return _PageScroll(
      children: [
        const _StorageErrorBanner(),
        _PageHeading(
          title: title,
          subtitle:
              selectedPantry?.description ??
              'Пошук, фільтрування та облік запасів',
          actionLabel: 'Додати запас',
          actionIcon: Icons.add,
          onAction: () => _openItemForm(context, pantryId: widget.pantryId),
        ),
        _AppCard(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Пошук запасів…',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<String?>(
                  key: ValueKey(
                    provider.categories.any((value) => value.id == _categoryId)
                        ? _categoryId
                        : null,
                  ),
                  initialValue:
                      provider.categories.any(
                        (value) => value.id == _categoryId,
                      )
                      ? _categoryId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Категорія',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Усі категорії'),
                    ),
                    for (final category in provider.categories)
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                ),
              ),
              SizedBox(
                width: 190,
                child: DropdownButtonFormField<StockFilter>(
                  initialValue: _filter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Фільтр',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: StockFilter.all,
                      child: Text('Усі стани'),
                    ),
                    DropdownMenuItem(
                      value: StockFilter.expiring,
                      child: Text('Скоро закінчиться'),
                    ),
                    DropdownMenuItem(
                      value: StockFilter.expired,
                      child: Text('Прострочені'),
                    ),
                    DropdownMenuItem(
                      value: StockFilter.lowStock,
                      child: Text('Мало запасу'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _filter = value);
                  },
                ),
              ),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<StockSort>(
                  initialValue: _sort,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Сортування',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: StockSort.name,
                      child: Text('За назвою'),
                    ),
                    DropdownMenuItem(
                      value: StockSort.expiration,
                      child: Text('За терміном'),
                    ),
                    DropdownMenuItem(
                      value: StockSort.quantity,
                      child: Text('За кількістю'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _sort = value);
                  },
                ),
              ),
              IconButton(
                tooltip: _descending ? 'За зростанням' : 'За спаданням',
                onPressed: () => setState(() => _descending = !_descending),
                icon: Icon(
                  _descending ? Icons.south : Icons.north,
                  color: olive,
                ),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          const _EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Запасів не знайдено',
            message: 'Змініть параметри пошуку або додайте новий запас.',
          )
        else
          _AppCard(
            padding: EdgeInsets.zero,
            child: ListView.separated(
              ///////////
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) => _StockRow(item: items[index]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'Показано ${items.length} з ${provider.items.length} запасів',
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.item});

  final StockItem item;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final category = provider.categories
        .where((value) => value.id == item.categoryId)
        .firstOrNull;
    final status = item.isExpired
        ? 'Прострочено'
        : item.isExpiringSoon
        ? 'Закінчується'
        : item.isLowStock
        ? 'Мало запасу'
        : 'У нормі';
    final statusColor = item.isExpired
        ? Colors.red.shade700
        : item.isLowStock || item.isExpiringSoon
        ? const Color(0xFF9A6B18)
        : olive;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          PantryPhoto(
            url: item.photoUrl,
            size: 38,
            icon: Icons.inventory_2_outlined,
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (item.brand.isNotEmpty)
                  Text(
                    item.brand,
                    style: const TextStyle(color: Colors.black45, fontSize: 12),
                  ),
              ],
            ),
          ),
          Expanded(flex: 2, child: Text(category?.name ?? 'Без категорії')),
          Expanded(
            child: Text('${_formatQuantity(item.quantity)} ${item.unit}'),
          ),
          Expanded(
            flex: 2,
            child: Text(
              item.expirationDate == null
                  ? '—'
                  : _formatDate(item.expirationDate!),
            ),
          ),
          _StatusChip(label: status, color: statusColor),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Переглянути',
            onPressed: () => _openItemDetails(context, item.id),
            icon: const Icon(Icons.visibility_outlined, size: 19),
          ),
          IconButton(
            tooltip: 'Редагувати',
            onPressed: () => _openItemForm(context, item: item),
            icon: const Icon(Icons.edit_outlined, size: 19, color: olive),
          ),
          IconButton(
            tooltip: 'Видалити',
            onPressed: () => _confirmDelete(
              context,
              title: 'Видалити запас?',
              message: '«${item.name}» буде видалено з комори.',
              onDelete: () => provider.deleteItem(item.id),
            ),
            icon: const Icon(Icons.delete_outline, size: 19),
          ),
        ],
      ),
    );
  }
}
