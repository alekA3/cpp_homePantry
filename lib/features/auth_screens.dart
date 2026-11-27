// Форми входу, реєстрації та відновлення пароля.
part of '../pantry_app.dart';

// Спільна картка для форм авторизації.
class AuthCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const AuthCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 390,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E5DE)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    );
  }
}

// Спільна оболонка екранів авторизації.
class AuthLayout extends StatelessWidget {
  final Widget child;

  const AuthLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: olive,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.kitchen_outlined,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Домашня комора',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 28),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthDivider extends StatelessWidget {
  const _AuthDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: Color(0xFFE1E2D9))),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('АБО', style: TextStyle(color: Colors.grey)),
        ),
        Expanded(child: Divider(color: Color(0xFFE1E2D9))),
      ],
    );
  }
}

class _GoogleSignInButton extends StatelessWidget {
  const _GoogleSignInButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Text(
          'G',
          style: TextStyle(
            color: olive,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        label: const Text('Увійти через Google'),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.black87,
          side: const BorderSide(color: Color(0xFFD1D5DB)),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
      ),
    );
  }
}

class _AuthTextField extends StatefulWidget {
  const _AuthTextField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.validator,
    this.isPassword = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final bool isPassword;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;

  @override
  State<_AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<_AuthTextField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: widget.controller,
            obscureText: widget.isPassword && _obscureText,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            autofillHints: widget.autofillHints,
            validator: widget.validator,
            decoration: InputDecoration(
              hintText: widget.hint,
              filled: true,
              fillColor: const Color(0xFFF8F8F5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
              ),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      onPressed: () {
                        setState(() => _obscureText = !_obscureText);
                      },
                      icon: Icon(
                        _obscureText
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.repository});

  final AuthRepository repository;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isSubmitting = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => isSubmitting = true);
    try {
      await widget.repository.signIn(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => isSubmitting = true);
    try {
      final signedIn = await widget.repository.signInWithGoogle();
      if (!signedIn && mounted) _showMessage('Вхід через Google скасовано.');
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    unawaited(_showAppMessage(context, message));
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AuthCard(
        title: 'Вхід',
        subtitle: 'Увійдіть, щоб продовжити роботу',
        children: [
          Form(
            key: formKey,
            child: Column(
              children: [
                _AuthTextField(
                  label: 'Електронна пошта',
                  hint: 'name@example.com',
                  controller: emailController,
                  validator: validateEmail,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                ),
                _AuthTextField(
                  label: 'Пароль',
                  hint: 'Введіть пароль',
                  controller: passwordController,
                  validator: validatePassword,
                  isPassword: true,
                  autofillHints: const [AutofillHints.password],
                ),
                AppButton(
                  text: 'Увійти',
                  onPressed: isSubmitting ? null : _signIn,
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ForgotPasswordScreen(repository: widget.repository),
                  ),
                );
              },
              child: const Text(
                'Забули пароль?',
                style: TextStyle(color: olive),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _AuthDivider(),
          const SizedBox(height: 14),
          _GoogleSignInButton(
            onPressed: isSubmitting ? null : _signInWithGoogle,
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        RegisterScreen(repository: widget.repository),
                  ),
                );
              },
              child: const Text(
                'Немає акаунта? Зареєструватися',
                style: TextStyle(color: olive),
              ),
            ),
          ),
          if (isSubmitting) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}

// 2. Реєстрація.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.repository});

  final AuthRepository repository;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isSubmitting = false;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => isSubmitting = true);
    try {
      await widget.repository.signUp(
        name: nameController.text.trim(),
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => isSubmitting = true);
    try {
      final signedIn = await widget.repository.signInWithGoogle();
      if (signedIn && mounted) {
        Navigator.of(context).pop();
      } else if (mounted) {
        _showMessage('Вхід через Google скасовано.');
      }
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    unawaited(_showAppMessage(context, message));
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AuthCard(
        title: 'Реєстрація',
        subtitle: 'Створіть акаунт для домашньої комори',
        children: [
          Form(
            key: formKey,
            child: Column(
              children: [
                _AuthTextField(
                  label: 'Ім’я',
                  hint: 'Ваше ім’я',
                  controller: nameController,
                  validator: validateName,
                  textCapitalization: TextCapitalization.words,
                ),
                _AuthTextField(
                  label: 'Електронна пошта',
                  hint: 'name@example.com',
                  controller: emailController,
                  validator: validateEmail,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.newUsername],
                ),
                _AuthTextField(
                  label: 'Пароль',
                  hint: 'Введіть пароль',
                  controller: passwordController,
                  validator: validatePassword,
                  isPassword: true,
                  autofillHints: const [AutofillHints.newPassword],
                ),
                AppButton(
                  text: 'Зареєструватися',
                  onPressed: isSubmitting ? null : _register,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const _AuthDivider(),
          const SizedBox(height: 14),
          _GoogleSignInButton(
            onPressed: isSubmitting ? null : _signInWithGoogle,
          ),
          if (isSubmitting) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Уже маєте акаунт? Увійти',
                style: TextStyle(color: olive),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.repository});

  final AuthRepository repository;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  bool isSubmitting = false;

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => isSubmitting = true);
    late final String message;
    try {
      await widget.repository.sendPasswordResetEmail(
        email: emailController.text.trim(),
      );
      message = 'Якщо для цієї адреси є акаунт, надіслано лист для відновлення пароля.';
    } catch (error) {
      message = _passwordResetErrorMessage(error);
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
    if (mounted) {
      await _showAppMessage(context, message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: AuthCard(
        title: 'Відновлення пароля',
        subtitle: 'Введіть електронну пошту для відновлення доступу',
        children: [
          Form(
            key: formKey,
            child: _AuthTextField(
              label: 'Електронна пошта',
              hint: 'name@example.com',
              controller: emailController,
              validator: validateEmail,
              keyboardType: TextInputType.emailAddress,
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 8),
            child: Text(
              'Якщо ви входили лише через Google і ще не встановили пароль, спершу увійдіть через Google, відкрийте профіль і встановіть пароль. Після цього можна буде надіслати лист для його скидання.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
          AppButton(
            text: 'Відновити пароль',
            onPressed: isSubmitting ? null : _sendResetEmail,
          ),
          if (isSubmitting) const Center(child: CircularProgressIndicator()),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Повернутися до входу',
                style: TextStyle(color: olive),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
