// Деталі запасу та зміна кількості.
part of 'pantry_screens.dart';

class StockDetailScreen extends StatelessWidget {
  const StockDetailScreen({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final item = provider.items
        .where((value) => value.id == itemId)
        .firstOrNull;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Запас видалено або він недоступний.')),
      );
    }
    final category = provider.categories
        .where((value) => value.id == item.categoryId)
        .firstOrNull;
    final pantry = provider.pantries
        .where((value) => value.id == item.pantryId)
        .firstOrNull;
    return Scaffold(
      backgroundColor: pageColor,
      appBar: AppBar(
        title: Text('Деталі запасу: ${item.name}'),
        actions: [
          IconButton(
            tooltip: 'Редагувати',
            onPressed: () => _openItemForm(context, item: item),
            icon: const Icon(Icons.edit_outlined, color: olive),
          ),
          IconButton(
            tooltip: 'Видалити',
            onPressed: () => _confirmDelete(
              context,
              title: 'Видалити запас?',
              message: '«${item.name}» буде видалено з комори.',
              onDelete: () async {
                await provider.deleteItem(item.id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: _PageScroll(
        children: [
          const _StorageErrorBanner(),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > 720;
              final details = _AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PantryPhoto(
                      url: item.photoUrl,
                      size: 132,
                      icon: Icons.inventory_2_outlined,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StatusChip(
                          label: category?.name ?? 'Без категорії',
                          color: olive,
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
                    const SizedBox(height: 14),
                    Text(
                      item.name,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (item.brand.isNotEmpty)
                      Text(
                        'Виробник: ${item.brand}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    const Divider(height: 30),
                    Wrap(
                      spacing: 26,
                      runSpacing: 16,
                      children: [
                        _DetailValue(
                          label: 'ПОТОЧНА КІЛЬКІСТЬ',
                          value:
                              '${_formatQuantity(item.quantity)} ${item.unit}',
                        ),
                        _DetailValue(
                          label: 'МІНІМАЛЬНИЙ ЗАПАС',
                          value:
                              '${_formatQuantity(item.minimumQuantity)} ${item.unit}',
                        ),
                        _DetailValue(
                          label: 'ТЕРМІН ПРИДАТНОСТІ',
                          value: item.expirationDate == null
                              ? 'Не застосовується'
                              : _formatDate(item.expirationDate!),
                        ),
                        _DetailValue(
                          label: 'КОМОРА',
                          value: pantry?.name ?? 'Комора недоступна',
                        ),
                      ],
                    ),
                    const Divider(height: 30),
                    const Text(
                      'ОПИС ТА ПРИМІТКИ',
                      style: TextStyle(
                        color: olive,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(item.notes.isEmpty ? 'Приміток немає.' : item.notes),
                  ],
                ),
              );
              final preview = _AppCard(
                child: Column(
                  children: [
                    Container(
                      height: 190,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: lightOlive,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        color: olive,
                        size: 54,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _DetailValue(
                      label: 'ДОДАНО',
                      value: _formatDate(item.createdAt),
                    ),
                    const SizedBox(height: 12),
                    _DetailValue(
                      label: 'ОСТАННЄ ОНОВЛЕННЯ',
                      value: _formatDate(item.updatedAt),
                    ),
                  ],
                ),
              );
              if (!wide) {
                return Column(
                  children: [
                    preview,
                    const SizedBox(height: 16),
                    details,
                    const SizedBox(height: 16),
                    _QuantityActions(item: item),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 270, child: preview),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      children: [
                        details,
                        const SizedBox(height: 16),
                        _QuantityActions(item: item),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuantityActions extends StatelessWidget {
  const _QuantityActions({required this.item});

  final StockItem item;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<PantryProvider>();
    return _DashboardCard(
      title: 'Швидке керування кількістю',
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: item.quantity <= 0
                  ? null
                  : () => _perform(
                      context,
                      () => provider.changeQuantity(item.id, -1),
                    ),
              icon: const Icon(Icons.remove),
              label: const Text('Використати 1'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () =>
                  _perform(context, () => provider.changeQuantity(item.id, 1)),
              icon: const Icon(Icons.add),
              label: const Text('Додати 1'),
            ),
          ),
        ],
      ),
    );
  }
}
