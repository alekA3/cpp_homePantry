// Внутрішні нагадування та список покупок.
part of 'pantry_screens.dart';

class ReminderListScreen extends StatelessWidget {
  const ReminderListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final state = context.watch<ReminderProvider?>();
    final active = state?.reminders;
    List<StockItem> matching(
      ReminderType type,
      bool Function(StockItem) fallback,
    ) {
      if (active == null) return provider.items.where(fallback).toList();
      final ids = active
          .where((value) => value.type == type)
          .map((value) => value.stockItemId)
          .toSet();
      return provider.items.where((item) => ids.contains(item.id)).toList();
    }

    final expired = matching(ReminderType.expired, (item) => item.isExpired);
    final expiring = matching(
      ReminderType.expiring,
      (item) => item.isExpiringSoon,
    );
    final lowStock = matching(ReminderType.lowStock, (item) => item.isLowStock);
    return _PageScroll(
      children: [
        const _StorageErrorBanner(),
        _PageHeading(
          title: 'Нагадування',
          subtitle: 'Запаси, які потребують вашої уваги',
        ),
        if (state?.error case final message?) Text(message),
        _ReminderGroup(
          title: 'Термін придатності минув',
          icon: Icons.error_outline,
          items: expired,
          critical: true,
        ),
        _ReminderGroup(
          title: 'Термін придатності наближається',
          icon: Icons.calendar_today_outlined,
          items: expiring,
        ),
        _ReminderGroup(
          title: 'Низький запас',
          icon: Icons.inventory_2_outlined,
          items: lowStock,
          shoppingAction: provider.usesCloud,
        ),
        if (provider.usesCloud)
          _ReminderGroup(
            title: 'Список покупок',
            icon: Icons.shopping_cart_outlined,
            items: provider.items.where((item) => item.shopping).toList(),
            shoppingAction: true,
          ),
      ],
    );
  }
}

class _ReminderGroup extends StatelessWidget {
  const _ReminderGroup({
    required this.title,
    required this.icon,
    required this.items,
    this.critical = false,
    this.shoppingAction = false,
  });

  final String title;
  final IconData icon;
  final List<StockItem> items;
  final bool critical;
  final bool shoppingAction;

  @override
  Widget build(BuildContext context) {
    return _DashboardCard(
      title: title,
      icon: icon,
      child: items.isEmpty
          ? const _EmptyHint('Немає запасів у цій групі.')
          : Column(
              children: [
                for (final item in items)
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: _IconTile(
                        icon: Icons.inventory_2_outlined,
                        tint: critical ? Colors.red.shade50 : lightOlive,
                      ),
                      title: Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${item.quantity} ${item.unit} · ${item.expirationDate == null ? 'без терміну' : _formatDate(item.expirationDate!)}',
                      ),
                      onTap: () => _openItemDetails(context, item.id),
                      trailing: shoppingAction
                          ? IconButton(
                              tooltip: item.shopping
                                  ? 'Прибрати зі списку покупок'
                                  : 'Додати до списку покупок',
                              icon: Icon(
                                item.shopping
                                    ? Icons.remove_shopping_cart_outlined
                                    : Icons.add_shopping_cart_outlined,
                              ),
                              onPressed: () => _perform(
                                context,
                                () => context
                                    .read<PantryProvider>()
                                    .setShopping(item.id, !item.shopping),
                              ),
                            )
                          : OutlinedButton(
                              onPressed: () =>
                                  _openItemDetails(context, item.id),
                              child: const Text('Переглянути'),
                            ),
                    ),
                  ),
              ],
            ),
    );
  }
}
