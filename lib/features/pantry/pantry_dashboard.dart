// Підсумки запасів і швидкі дії.
part of 'pantry_screens.dart';

class PantryDashboardScreen extends StatelessWidget {
  const PantryDashboardScreen({super.key, required this.onOpenSection});

  final ValueChanged<String> onOpenSection;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final allItems = provider.items;
    final expired = allItems.where((item) => item.isExpired).toList();
    final expiring = allItems.where((item) => item.isExpiringSoon).toList();
    final lowStock = allItems.where((item) => item.isLowStock).toList();
    final categoryCounts = provider.categories
        .map(
          (category) => (
            category: category,
            count: allItems
                .where((item) => item.categoryId == category.id)
                .length,
          ),
        )
        .where((entry) => entry.count > 0)
        .toList();

    return _PageScroll(
      children: [
        const _StorageErrorBanner(),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 900 ? 3 : 1;
            return _ResponsiveCards(
              columns: columns,
              children: [
                _MetricCard(
                  label: 'АКТИВНА КОМОРА',
                  value: provider.pantries.isEmpty
                      ? 'Немає комор'
                      : provider.pantries.first.name,
                  icon: Icons.kitchen_outlined,
                ),
                _MetricCard(
                  label: 'УСЬОГО ЗАПАСІВ',
                  value: '${allItems.length} позицій',
                  icon: Icons.inventory_2_outlined,
                ),
                _MetricCard(
                  label: 'ПОТРЕБУЮТЬ УВАГИ',
                  value:
                      '${expired.length + expiring.length + lowStock.length}',
                  icon: Icons.notifications_none,
                ),
              ],
            );
          },
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final chart = _DashboardCard(
              title: 'Запаси за категоріями',
              child: categoryCounts.isEmpty
                  ? const _EmptyHint('Додайте перші запаси до комори.')
                  : Column(
                      children: [
                        for (final entry in categoryCounts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 13),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 140,
                                  child: Text(
                                    entry.category.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: entry.count / allItems.length,
                                      minHeight: 10,
                                      color: olive,
                                      backgroundColor: lightOlive,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text('${entry.count}'),
                              ],
                            ),
                          ),
                      ],
                    ),
            );
            final alerts = _DashboardCard(
              title: 'Швидкі дії',
              child: Column(
                children: [
                  _QuickAction(
                    label: 'Переглянути запаси',
                    icon: Icons.inventory_2_outlined,
                    onTap: () => onOpenSection('all-stock'),
                  ),
                  _QuickAction(
                    label: 'Переглянути нагадування',
                    icon: Icons.notifications_none,
                    onTap: () => onOpenSection('reminders'),
                  ),
                  _QuickAction(
                    label: 'Додати запас',
                    icon: Icons.add,
                    onTap: () => _openItemForm(context),
                  ),
                ],
              ),
            );
            if (!wide) {
              return Column(
                children: [chart, const SizedBox(height: 16), alerts],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: chart),
                const SizedBox(width: 16),
                Expanded(child: alerts),
              ],
            );
          },
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final lowStockCard = _DashboardCard(
              title: 'Низький рівень запасу',
              child: _ItemPreviewList(
                items: lowStock.take(3).toList(),
                emptyText: 'Усі запаси в достатній кількості.',
                onOpen: (item) => _openItemDetails(context, item.id),
              ),
            );
            final expiryCard = _DashboardCard(
              title: 'Термін придатності',
              child: _ItemPreviewList(
                items: [...expired, ...expiring].take(3).toList(),
                emptyText: 'Немає запасів із близьким терміном.',
                onOpen: (item) => _openItemDetails(context, item.id),
              ),
            );
            if (!wide) {
              return Column(
                children: [
                  lowStockCard,
                  const SizedBox(height: 16),
                  expiryCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: lowStockCard),
                const SizedBox(width: 16),
                Expanded(child: expiryCard),
              ],
            );
          },
        ),
      ],
    );
  }
}
