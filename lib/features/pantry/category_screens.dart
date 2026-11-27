// Перелік категорій, їх редагування та перегляд пов’язаних запасів.
part of 'pantry_screens.dart';

class CategoryListScreen extends StatelessWidget {
  const CategoryListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    return _PageScroll(
      children: [
        const _StorageErrorBanner(),
        _PageHeading(
          title: 'Категорії',
          subtitle: 'Групування запасів за призначенням',
          actionLabel: 'Створити категорію',
          actionIcon: Icons.add,
          onAction: () => _openCategoryForm(context),
        ),
        _CategoryGrid(categories: provider.categories),
      ],
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.categories});

  final List<PantryCategory> categories;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1000
            ? 3
            : constraints.maxWidth >= 620
            ? 2
            : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 0,
            childAspectRatio: columns == 1 ? 3.2 : 2.3,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) =>
              _CategoryCard(category: categories[index]),
        );
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final PantryCategory category;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final count = provider.items
        .where((item) => item.categoryId == category.id)
        .length;
    return _AppCard(
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CategoryDetailScreen(categoryId: category.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconTile(icon: _categoryIcon(category.name)),
              const Spacer(),
              IconButton(
                tooltip: 'Редагувати категорію',
                onPressed: () => _openCategoryForm(context, category: category),
                icon: const Icon(Icons.edit_outlined, color: olive),
              ),
              IconButton(
                tooltip: 'Видалити категорію',
                onPressed: () => _confirmDelete(
                  context,
                  title: 'Видалити категорію?',
                  message:
                      'Категорію можна видалити лише без пов’язаних запасів.',
                  onDelete: () => provider.deleteCategory(category.id),
                ),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            category.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '$count ${_itemWord(count)}',
            style: const TextStyle(color: Colors.black45, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class CategoryDetailScreen extends StatelessWidget {
  const CategoryDetailScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final category = provider.categories
        .where((value) => value.id == categoryId)
        .firstOrNull;
    if (category == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Категорія видалена або недоступна.')),
      );
    }
    final items = provider.filteredItems(categoryId: categoryId);
    return Scaffold(
      backgroundColor: pageColor,
      appBar: AppBar(title: Text(category.name)),
      body: _PageScroll(
        children: [
          const _StorageErrorBanner(),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Запаси в категорії · ${items.length} ${_itemWord(items.length)}',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: Colors.black54),
            ),
          ),
          if (items.isEmpty)
            const _EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'У цій категорії поки немає запасів',
              message: 'Додайте запас, щоб він відображався тут.',
            )
          else
            for (final item in items) _CategoryStockCard(item: item),
        ],
      ),
    );
  }
}

class _CategoryStockCard extends StatelessWidget {
  const _CategoryStockCard({required this.item});

  final StockItem item;

  @override
  Widget build(BuildContext context) {
    final pantryName =
        context
            .watch<PantryProvider>()
            .pantries
            .where((value) => value.id == item.pantryId)
            .firstOrNull
            ?.name ??
        'Комора недоступна';
    return _AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusChip(
                label: item.isExpired
                    ? 'Прострочено'
                    : item.isExpiringSoon
                    ? 'Закінчується'
                    : item.isLowStock
                    ? 'Мало запасу'
                    : 'У нормі',
                color: item.isExpired ? Colors.red.shade700 : olive,
              ),
            ],
          ),
          if (item.brand.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Виробник: ${item.brand}',
              style: const TextStyle(color: Colors.black54),
            ),
          ],
          const Divider(height: 24),
          Wrap(
            spacing: 26,
            runSpacing: 14,
            children: [
              _DetailValue(label: 'КОМОРА', value: pantryName),
              _DetailValue(
                label: 'ПОТОЧНА КІЛЬКІСТЬ',
                value: '${_formatQuantity(item.quantity)} ${item.unit}',
              ),
              _DetailValue(
                label: 'МІНІМАЛЬНИЙ ЗАПАС',
                value: '${_formatQuantity(item.minimumQuantity)} ${item.unit}',
              ),
              _DetailValue(
                label: 'ТЕРМІН ПРИДАТНОСТІ',
                value: item.expirationDate == null
                    ? 'Не застосовується'
                    : _formatDate(item.expirationDate!),
              ),
              _DetailValue(label: 'ДОДАНО', value: _formatDate(item.createdAt)),
              _DetailValue(
                label: 'ОСТАННЄ ОНОВЛЕННЯ',
                value: _formatDate(item.updatedAt),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            item.notes.isEmpty ? 'Приміток немає.' : item.notes,
            style: const TextStyle(color: Colors.black87),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openItemDetails(context, item.id),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Деталі запасу'),
            ),
          ),
        ],
      ),
    );
  }
}

class CategoryFormScreen extends StatefulWidget {
  const CategoryFormScreen({super.key, this.category});

  final PantryCategory? category;

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.category?.name ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<PantryProvider>().saveCategory(
        id: widget.category?.id,
        name: _name.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        _showFeedback(context, 'Не вдалося зберегти категорію: $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageColor,
      appBar: AppBar(
        title: Text(
          widget.category == null
              ? 'Створити категорію'
              : 'Редагувати категорію',
        ),
      ),
      body: Form(
        key: _formKey,
        child: _PageScroll(
          children: [
            _AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FormTextField(
                    controller: _name,
                    label: 'Назва категорії',
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Введіть назву категорії.'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    children: [
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('Скасувати'),
                      ),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? 'Збереження…' : 'Зберегти'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
