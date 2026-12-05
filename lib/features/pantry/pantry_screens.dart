// Екрани комор, запасів, категорій і нагадувань.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloud/cloud_models.dart';
import '../../core/cloud/media_provider.dart';
import '../../core/cloud/reminder_provider.dart';
import '../../core/widgets/photo_field.dart';
import '../../core/pantry/pantry_models.dart';
import '../../core/pantry/pantry_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/validation/form_validators.dart';

part 'pantry_dashboard.dart';
part 'pantry_list.dart';
part 'stock_list.dart';
part 'stock_detail.dart';
part 'stock_form.dart';
part 'pantry_form.dart';
part 'category_screens.dart';
part 'reminder_screen.dart';
part 'pantry_widgets.dart';

class PantrySectionScreen extends StatelessWidget {
  const PantrySectionScreen({
    super.key,
    required this.sectionKey,
    this.pantryId,
    required this.onOpenSection,
  });

  final String sectionKey;
  final String? pantryId;
  final ValueChanged<String> onOpenSection;

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<PantryProvider>();
    if (inventory.storageError != null) {
      return const _PageScroll(children: [_StorageErrorBanner()]);
    }
    if (inventory.isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Завантаження запасів',
        ),
      );
    }
    return switch (sectionKey) {
      'home' => PantryDashboardScreen(onOpenSection: onOpenSection),
      'pantries' => PantryListScreen(
        onOpenPantry: (id) => onOpenSection('pantry:$id'),
      ),
      'all-stock' => const StockListScreen(),
      'categories' => const CategoryListScreen(),
      'reminders' => const ReminderListScreen(),
      _ when pantryId != null => StockListScreen(pantryId: pantryId),
      _ => const Center(child: Text('Розділ не знайдено.')),
    };
  }
}
