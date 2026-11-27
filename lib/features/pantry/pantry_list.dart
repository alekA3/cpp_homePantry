// Перелік комор і дії над коморою.
part of 'pantry_screens.dart';

class PantryListScreen extends StatelessWidget {
  const PantryListScreen({super.key, required this.onOpenPantry});

  final ValueChanged<String> onOpenPantry;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    return _PageScroll(
      children: [
        const _StorageErrorBanner(),
        _PageHeading(
          title: 'Ваші комори',
          subtitle: 'Список усіх місць зберігання',
          actionLabel: 'Створити комору',
          actionIcon: Icons.add,
          onAction: () => _openPantryForm(context),
        ),
        if (provider.pantries.isEmpty)
          const _EmptyState(
            icon: Icons.kitchen_outlined,
            title: 'Комор ще немає',
            message: 'Створіть комору, щоб упорядкувати домашні запаси.',
          )
        else
          for (final pantry in provider.pantries)
            _PantryCard(pantry: pantry, onOpen: () => onOpenPantry(pantry.id)),
      ],
    );
  }
}

class _PantryCard extends StatelessWidget {
  const _PantryCard({required this.pantry, required this.onOpen});

  final Pantry pantry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final count = provider.items
        .where((item) => item.pantryId == pantry.id)
        .length;
    return _AppCard(
      onTap: onOpen,
      child: Row(
        children: [
          const _IconTile(icon: Icons.kitchen_outlined),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pantry.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  pantry.description.isEmpty
                      ? 'Опис не додано'
                      : pantry.description,
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 5),
                Text(
                  pantry.isDeleting
                      ? 'Видалення розпочато. Можна повторити дію.'
                      : '$count запасів · Створено ${_formatDate(pantry.createdAt)}',
                  style: const TextStyle(color: Colors.black45, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Відкрити запаси',
            onPressed: onOpen,
            icon: const Icon(Icons.arrow_forward_ios, size: 17),
          ),
          IconButton(
            tooltip: 'Редагувати комору',
            onPressed: pantry.isDeleting
                ? null
                : () => _openPantryForm(context, pantry: pantry),
            icon: const Icon(Icons.edit_outlined, color: olive),
          ),
          IconButton(
            tooltip: 'Видалити комору',
            onPressed: () => _confirmDelete(
              context,
              title: 'Видалити комору?',
              message: 'Комору та її запаси буде видалено разом із нагадуваннями й фото.',
              onDelete: () => provider.deletePantry(pantry.id),
            ),
            icon: const Icon(Icons.delete_outline, color: Colors.black45),
          ),
        ],
      ),
    );
  }
}
