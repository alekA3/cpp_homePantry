// Спільні валідатори форм профілю, входу та запасів.
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Введіть електронну пошту.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Введіть коректну електронну пошту.';
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Введіть пароль.';
  if (value.length < 6) return 'Пароль має містити щонайменше 6 символів.';
  return null;
}

String? validateName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Введіть ім’я.';
  if (!RegExp(
    r"^[A-Za-zА-Яа-яІіЇїЄєҐґ]+(?:[ '\u2019\u02BC-][A-Za-zА-Яа-яІіЇїЄєҐґ]+)*$",
  ).hasMatch(name)) {
    return 'Використовуйте літери, пробіли, апострофи або дефіс.';
  }
  return null;
}

String? validateQuantity(String? value) {
  final number = double.tryParse((value ?? '').replaceAll(',', '.'));
  if (number == null || !number.isFinite || number < 0) {
    return 'Введіть число не менше нуля.';
  }
  if (number > 1e15) return 'Введіть число не більше 1 000 000 000 000 000.';
  return null;
}
