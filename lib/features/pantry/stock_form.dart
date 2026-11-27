// Форма запасу, включно з перевіркою полів та фото.
part of 'pantry_screens.dart';

class StockFormScreen extends StatefulWidget {
  const StockFormScreen({super.key, this.item, this.pantryId});

  final StockItem? item;
  final String? pantryId;

  @override
  State<StockFormScreen> createState() => _StockFormScreenState();
}

class _StockFormScreenState extends State<StockFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _brand;
  late final TextEditingController _quantity;
  late final TextEditingController _minimum;
  late final TextEditingController _notes;
  late String? _pantryId;
  late String? _categoryId;
  String _unit = 'шт';
  DateTime? _expirationDate;
  bool _saving = false;
  PhotoSelection? _photo;
  bool _removePhoto = false;

  Future<void> _pickPhoto() async {
    try {
      final photo = await context.read<MediaProvider>().pick();
      if (mounted && photo != null) {
        setState(() {
          _photo = photo;
          _removePhoto = false;
        });
      }
    } catch (error) {
      if (mounted) _showFeedback(context, 'Не вдалося вибрати фото. $error');
    }
  }

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _brand = TextEditingController(text: item?.brand ?? '');
    _quantity = TextEditingController(
      text: item == null ? '' : _formatQuantity(item.quantity),
    );
    _minimum = TextEditingController(
      text: item == null ? '' : _formatQuantity(item.minimumQuantity),
    );
    _notes = TextEditingController(text: item?.notes ?? '');
    _pantryId = item?.pantryId ?? widget.pantryId;
    _categoryId = item?.categoryId;
    _unit = item?.unit ?? 'шт';
    _expirationDate = item?.expirationDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _brand.dispose();
    _quantity.dispose();
    _minimum.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pantryId == null || _categoryId == null) {
      _showFeedback(
        context,
        'Оберіть комору й категорію. За потреби створіть їх у меню.',
      );
      return;
    }
    final provider = context.read<PantryProvider>();
    final media = context.read<MediaProvider?>();
    // Для нового запасу ID потрібен ще до запису у Firestore, щоб побудувати шлях фото.
    final itemId = widget.item?.id ?? provider.newItemId();
    setState(() => _saving = true);
    try {
      Future<void> save(MediaFile? photo) => provider.saveItem(
        id: widget.item?.id,
        newId: itemId,
        originalQuantity: widget.item?.quantity,
        photo: photo,
        removePhoto: _removePhoto,
        pantryId: _pantryId!,
        name: _name.text,
        categoryId: _categoryId!,
        brand: _brand.text,
        quantity: double.parse(_quantity.text.replaceAll(',', '.')),
        unit: _unit,
        minimumQuantity: double.parse(_minimum.text.replaceAll(',', '.')),
        expirationDate: _expirationDate,
        notes: _notes.text,
      );
      final photo = _photo;
      if (photo != null && media != null) {
        await media.save(
          photo,
          entityType: 'stock',
          entityId: itemId,
          commit: save,
        );
      } else {
        await save(null);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) _showFeedback(context, 'Не вдалося зберегти запас: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PantryProvider>();
    final media = context.watch<MediaProvider?>();
    if (!provider.pantries.any((value) => value.id == _pantryId)) {
      _pantryId = provider.pantries.firstOrNull?.id;
    }
    if (!provider.categories.any((value) => value.id == _categoryId)) {
      _categoryId = provider.categories.firstOrNull?.id;
    }
    return Scaffold(
      backgroundColor: pageColor,
      appBar: AppBar(
        title: Text(widget.item == null ? 'Додати запас' : 'Редагувати запас'),
      ),
      body: Form(
        key: _formKey,
        child: _PageScroll(
          children: [
            const _StorageErrorBanner(),
            _AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (media != null) ...[
                    PhotoField(
                      selection: _photo,
                      url: _removePhoto ? null : widget.item?.photoUrl,
                      progress: media.progress,
                      onPick: _saving ? null : _pickPhoto,
                      onRemove: _saving
                          ? null
                          : () => setState(() {
                              _photo = null;
                              _removePhoto = true;
                            }),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (provider.pantries.isEmpty || provider.categories.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 14),
                      child: Text(
                        'Створіть комору та категорію, щоб додати запас.',
                      ),
                    ),
                  _FormTextField(
                    controller: _name,
                    label: 'Назва запасу',
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Введіть назву запасу.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 650;
                      final controls = [
                        DropdownButtonFormField<String>(
                          key: ValueKey(('pantry', _pantryId)),
                          initialValue: _pantryId,
                          validator: (value) =>
                              value == null ? 'Оберіть комору.' : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Комора',
                          ),
                          items: [
                            for (final pantry in provider.pantries)
                              DropdownMenuItem(
                                value: pantry.id,
                                child: Text(pantry.name),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _pantryId = value),
                        ),
                        DropdownButtonFormField<String>(
                          key: ValueKey(('category', _categoryId)),
                          initialValue: _categoryId,
                          validator: (value) =>
                              value == null ? 'Оберіть категорію.' : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Категорія',
                          ),
                          items: [
                            for (final category in provider.categories)
                              DropdownMenuItem(
                                value: category.id,
                                child: Text(category.name),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _categoryId = value),
                        ),
                      ];
                      if (compact) {
                        return Column(
                          children: [
                            controls[0],
                            const SizedBox(height: 14),
                            controls[1],
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: controls[0]),
                          const SizedBox(width: 14),
                          Expanded(child: controls[1]),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  _FormTextField(controller: _brand, label: 'Виробник'),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 650;
                      final quantity = _FormTextField(
                        controller: _quantity,
                        label: 'Кількість',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: validateQuantity,
                      );
                      final minimum = _FormTextField(
                        controller: _minimum,
                        label: 'Мінімальний запас',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: validateQuantity,
                      );
                      final unit = DropdownButtonFormField<String>(
                        initialValue: _unit,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Одиниця'),
                        items: const [
                          DropdownMenuItem(value: 'шт', child: Text('шт')),
                          DropdownMenuItem(value: 'кг', child: Text('кг')),
                          DropdownMenuItem(value: 'г', child: Text('г')),
                          DropdownMenuItem(value: 'л', child: Text('л')),
                          DropdownMenuItem(value: 'мл', child: Text('мл')),
                          DropdownMenuItem(
                            value: 'набір',
                            child: Text('набір'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _unit = value);
                        },
                      );
                      if (compact) {
                        return Column(
                          children: [
                            quantity,
                            const SizedBox(height: 14),
                            unit,
                            const SizedBox(height: 14),
                            minimum,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: quantity),
                          const SizedBox(width: 14),
                          SizedBox(width: 130, child: unit),
                          const SizedBox(width: 14),
                          Expanded(child: minimum),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate: _expirationDate ?? DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                        helpText: 'Термін придатності (необов’язково)',
                      );
                      if (selected != null) {
                        setState(() => _expirationDate = selected);
                      }
                    },
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      _expirationDate == null
                          ? 'Додати термін придатності'
                          : 'Термін придатності: ${_formatDate(_expirationDate!)}',
                    ),
                  ),
                  if (_expirationDate != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _expirationDate = null),
                        child: const Text('Очистити дату'),
                      ),
                    ),
                  const SizedBox(height: 14),
                  _FormTextField(
                    controller: _notes,
                    label: 'Опис та примітки',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 22),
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
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.check),
                        label: Text(_saving ? 'Збереження…' : 'Зберегти'),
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
