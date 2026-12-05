// Створення та редагування комори.
part of 'pantry_screens.dart';

class PantryFormScreen extends StatefulWidget {
  const PantryFormScreen({super.key, this.pantry});

  final Pantry? pantry;

  @override
  State<PantryFormScreen> createState() => _PantryFormScreenState();
}

class _PantryFormScreenState extends State<PantryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.pantry?.name ?? '');
    _description = TextEditingController(
      text: widget.pantry?.description ?? '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<PantryProvider>().savePantry(
        id: widget.pantry?.id,
        name: _name.text,
        description: _description.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) _showFeedback(context, 'Не вдалося зберегти комору: $error');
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
          widget.pantry == null ? 'Створити комору' : 'Редагувати комору',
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
                    label: 'Назва комори',
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Введіть назву комори.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  _FormTextField(
                    controller: _description,
                    label: 'Опис',
                    maxLines: 3,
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
