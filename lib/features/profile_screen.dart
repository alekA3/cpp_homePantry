// Редагування профілю, налаштування, пароль і фото користувача.
part of '../pantry_app.dart';

class ProfileContent extends StatefulWidget {
  final AuthUser user;
  final AuthRepository repository;

  const ProfileContent({
    super.key,
    required this.user,
    required this.repository,
  });

  @override
  State<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<ProfileContent> {
  final profileFormKey = GlobalKey<FormState>();
  final passwordFormKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final TextEditingController emailController;
  PhotoSelection? selectedPhoto;
  bool removePhoto = false;
  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool isEditing = false;
  bool isSavingProfile = false;
  bool isChangingPassword = false;
  bool isLinkingGoogle = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.user.displayName);
    emailController = TextEditingController(text: widget.user.email);
  }

  @override
  void didUpdateWidget(covariant ProfileContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.displayName != widget.user.displayName) {
      nameController.text = widget.user.displayName;
    }
    if (oldWidget.user.email != widget.user.email) {
      emailController.text = widget.user.email;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    unawaited(_showAppMessage(context, message));
  }

  Future<void> _pickPhoto() async {
    try {
      final photo = await context.read<MediaProvider>().pick();
      if (mounted && photo != null) {
        setState(() {
          selectedPhoto = photo;
          removePhoto = false;
        });
      }
    } catch (error) {
      if (mounted) _showMessage('Не вдалося вибрати фото. $error');
    }
  }

  Future<void> _saveProfile() async {
    if (!profileFormKey.currentState!.validate()) return;
    final profile = context.read<ProfileProvider?>();
    final media = context.read<MediaProvider?>();
    final email = emailController.text.trim();
    final name = nameController.text.trim();
    final changeEmail = email != widget.user.email;
    setState(() => isSavingProfile = true);
    try {
      if (changeEmail) {
        await widget.repository.requestEmailChange(email);
        if (mounted) emailController.text = widget.user.email;
      }
      if (name != widget.user.displayName) {
        if (profile != null) {
          await profile.saveName(name);
        } else {
          await widget.repository.updateProfile(
            displayName: name,
            photoUrl: widget.user.photoUrl,
          );
        }
      }
      final photo = selectedPhoto;
      if (profile != null && photo != null && media != null) {
        await media.save(
          photo,
          entityType: 'profile',
          entityId: widget.user.uid,
          commit: profile.savePhoto,
        );
      } else if (removePhoto) {
        await profile?.savePhoto(null);
      }
      if (!mounted) return;
      setState(() {
        isEditing = false;
        selectedPhoto = null;
        removePhoto = false;
      });
      _showMessage(
        changeEmail
            ? 'Підтвердьте нову адресу за посиланням у листі. Потім оновіть профіль.'
            : 'Профіль збережено.',
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          error is FirebaseAuthException
              ? _authErrorMessage(error)
              : 'Не вдалося зберегти профіль. $error',
        );
      }
    } finally {
      if (mounted) setState(() => isSavingProfile = false);
    }
  }

  Future<void> _saveReminderSettings(ReminderSettings settings) async {
    try {
      await context.read<ProfileProvider>().saveSettings(settings);
    } catch (error) {
      if (mounted) _showMessage('Не вдалося зберегти налаштування. $error');
    }
  }

  Future<void> _reloadIdentity() async {
    try {
      await widget.repository.reload();
      if (mounted && context.read<ProfileProvider?>()?.error != null) {
        await context.read<ProfileProvider>().retry();
      }
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    }
  }

  Future<void> _savePassword() async {
    if (!passwordFormKey.currentState!.validate()) return;
    setState(() => isChangingPassword = true);
    try {
      if (widget.user.hasPasswordProvider) {
        await widget.repository.changePassword(
          currentPassword: currentPasswordController.text,
          newPassword: newPasswordController.text,
        );
      } else {
        await widget.repository.setPassword(
          newPassword: newPasswordController.text,
        );
      }
      if (!mounted) return;
      currentPasswordController.clear();
      newPasswordController.clear();
      confirmPasswordController.clear();
      _showMessage(
        widget.user.hasPasswordProvider ? 'Пароль успішно змінено.' : 'Пароль встановлено. Тепер можна входити через Google або пошту й пароль.',
      );
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => isChangingPassword = false);
    }
  }

  Future<void> _linkGoogle() async {
    setState(() => isLinkingGoogle = true);
    try {
      final linked = await widget.repository.linkGoogleAccount();
      if (mounted) {
        _showMessage(
          linked
              ? 'Google під’єднано до акаунта.'
              : 'Під’єднання Google скасовано.',
        );
      }
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    } finally {
      if (mounted) setState(() => isLinkingGoogle = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await widget.repository.signOut();
      if (mounted) {
        unawaited(_showAppMessage(context, 'Ви вийшли з акаунта.'));
      }
    } catch (error) {
      if (mounted) _showMessage(_authErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      'Профіль',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  _buildAccountPanel(isWide),
                  if (context.watch<ProfileProvider?>()?.profile
                      case final profile?) ...[
                    const SizedBox(height: 24),
                    _profilePanel(
                      child: Column(
                        children: [
                          SwitchListTile(
                            title: const Text(
                              'Нагадування про термін придатності',
                            ),
                            value: profile.settings.expiration,
                            onChanged: (value) => _saveReminderSettings(
                              ReminderSettings(
                                expiration: value,
                                lowStock: profile.settings.lowStock,
                              ),
                            ),
                          ),
                          SwitchListTile(
                            title: const Text('Нагадування про низький запас'),
                            value: profile.settings.lowStock,
                            onChanged: (value) => _saveReminderSettings(
                              ReminderSettings(
                                expiration: profile.settings.expiration,
                                lowStock: value,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  _buildPasswordPanel(),
                  const SizedBox(height: 24),
                  _buildAccountStats(isWide),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAccountPanel(bool isWide) {
    final state = context.watch<ProfileProvider?>();
    final media = context.watch<MediaProvider?>();
    final profile = state?.profile;
    final photoUrl = profile == null ? widget.user.photoUrl : profile.photoUrl;
    final fields = Form(
      key: profileFormKey,
      child: Column(
        children: [
          _profileField(
            'ІМ’Я ТА ПРІЗВИЩЕ',
            controller: nameController,
            readOnly: !isEditing,
            validator: validateName,
          ),
          const SizedBox(height: 12),
          _profileField(
            'ЕЛЕКТРОННА ПОШТА',
            controller: emailController,
            readOnly: !isEditing,
            validator: validateEmail,
          ),
          if (state != null && profile == null && state.error == null)
            const LinearProgressIndicator(
              semanticsLabel: 'Завантаження профілю',
            ),
          if (state?.error case final message?)
            TextButton(
              onPressed: isSavingProfile ? null : state!.retry,
              child: Text('$message Повторити'),
            ),
          if (media?.cleanupError case final message?) Text(message),
          if (isEditing && media != null) ...[
            const SizedBox(height: 12),
            PhotoField(
              selection: selectedPhoto,
              url: removePhoto ? null : photoUrl,
              progress: media.progress,
              onPick: isSavingProfile ? null : _pickPhoto,
              onRemove: isSavingProfile
                  ? null
                  : () => setState(() {
                      selectedPhoto = null;
                      removePhoto = true;
                    }),
            ),
          ],
        ],
      ),
    );

    return _profilePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _UserAvatar(photoUrl: photoUrl),
                const SizedBox(width: 22),
                Expanded(child: fields),
              ],
            )
          else ...[
            _UserAvatar(photoUrl: photoUrl),
            const SizedBox(height: 18),
            fields,
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (!isEditing)
                ElevatedButton.icon(
                  onPressed: () => setState(() => isEditing = true),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('РЕДАГУВАТИ'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: olive,
                    foregroundColor: Colors.white,
                  ),
                )
              else ...[
                ElevatedButton.icon(
                  onPressed:
                      isSavingProfile || (state != null && profile == null)
                      ? null
                      : _saveProfile,
                  icon: const Icon(Icons.check, size: 17),
                  label: Text(isSavingProfile ? 'ЗБЕРЕЖЕННЯ…' : 'ЗБЕРЕГТИ'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: olive,
                    foregroundColor: Colors.white,
                  ),
                ),
                OutlinedButton(
                  onPressed: isSavingProfile
                      ? null
                      : () {
                          nameController.text = widget.user.displayName;
                          emailController.text = widget.user.email;
                          setState(() {
                            isEditing = false;
                            selectedPhoto = null;
                            removePhoto = false;
                          });
                        },
                  child: const Text('СКАСУВАТИ'),
                ),
              ],
              if (state != null)
                OutlinedButton.icon(
                  onPressed: isSavingProfile ? null : _reloadIdentity,
                  icon: const Icon(Icons.refresh),
                  label: const Text('ОНОВИТИ ПРОФІЛЬ'),
                ),
              OutlinedButton.icon(
                onPressed: isSavingProfile ? null : _signOut,
                icon: const Icon(Icons.logout, size: 17),
                label: const Text('ВИЙТИ'),
              ),
              if (!widget.user.hasGoogleProvider)
                OutlinedButton.icon(
                  onPressed: isLinkingGoogle ? null : _linkGoogle,
                  icon: const Icon(Icons.link, size: 17),
                  label: Text(
                    isLinkingGoogle ? 'ПІД’ЄДНАННЯ…' : 'ПІД’ЄДНАТИ GOOGLE',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profileField(
    String label, {
    TextEditingController? controller,
    String? initialValue,
    bool readOnly = false,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      readOnly: readOnly,
      validator: validator,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: olive,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
        filled: true,
        fillColor: isEditing ? Colors.white : pageColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: olive),
        ),
      ),
    );
  }

  Widget _buildPasswordPanel() {
    return _profilePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined, color: olive),
              SizedBox(width: 10),
              Text(
                'ЗМІНА ПАРОЛЯ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (!widget.user.hasPasswordProvider)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Встановіть пароль, щоб надалі входити в цей акаунт через Google або електронну пошту й пароль.',
              ),
            ),
          Form(
            key: passwordFormKey,
            child: Column(
              children: [
                if (widget.user.hasPasswordProvider) ...[
                  _passwordField(
                    'ПОТОЧНИЙ ПАРОЛЬ',
                    controller: currentPasswordController,
                    validator: (value) => value == null || value.isEmpty
                        ? 'Введіть поточний пароль.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                ],
                _passwordField(
                  'НОВИЙ ПАРОЛЬ',
                  controller: newPasswordController,
                  validator: validatePassword,
                ),
                const SizedBox(height: 12),
                _passwordField(
                  'ПІДТВЕРДІТЬ ПАРОЛЬ',
                  controller: confirmPasswordController,
                  validator: (value) {
                    if (value != newPasswordController.text) {
                      return 'Паролі не збігаються.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: isChangingPassword ? null : _savePassword,
            icon: const Icon(Icons.key, size: 17),
            label: Text(
              isChangingPassword
                  ? 'ЗБЕРЕЖЕННЯ…'
                  : widget.user.hasPasswordProvider
                  ? 'ЗМІНИТИ ПАРОЛЬ'
                  : 'ВСТАНОВИТИ ПАРОЛЬ',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: olive,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _passwordField(
    String label, {
    required TextEditingController controller,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: true,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: olive,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
        hintText: '••••••••',
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(22)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: olive),
        ),
      ),
    );
  }

  Widget _buildAccountStats(bool isWide) {
    final inventory = context.watch<PantryProvider>();
    final lastSignIn = widget.user.lastSignInAt;
    final stats = [
      _statCard('СТАТУС АКАУНТА', 'АКТИВНИЙ', Icons.circle),
      if (lastSignIn != null)
        _statCard(
          'ОСТАННІЙ ВХІД',
          MaterialLocalizations.of(context)
              .formatCompactDate(lastSignIn.toLocal()),
          Icons.schedule,
        ),
      _statCard(
        'ЗАПАСИ',
        inventory.isReady ? '${inventory.items.length}' : '—',
        Icons.inventory_2_outlined,
      ),
    ];
    if (isWide) {
      return Row(
        children: [
          for (var index = 0; index < stats.length; index++) ...[
            if (index > 0) const SizedBox(width: 16),
            Expanded(child: stats[index]),
          ],
        ],
      );
    }
    return Column(
      children: [
        for (var index = 0; index < stats.length; index++) ...[
          if (index > 0) const SizedBox(height: 12),
          stats[index],
        ],
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return _profilePanel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: olive,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(icon, size: 14, color: olive),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profilePanel({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(22),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: olive.withValues(alpha: 0.65)),
        boxShadow: const [
          BoxShadow(color: Color(0x333F472A), offset: Offset(3, 4)),
        ],
      ),
      child: child,
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.photoUrl});

  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    const size = 40.0;
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: StoredPhoto(url: photoUrl, fallback: _fallback(size)),
      ),
    );
  }

  Widget _fallback(double size) {
    return ColoredBox(
      color: lightOlive,
      child: Center(
        child: Icon(Icons.person, color: olive, size: size * 0.52),
      ),
    );
  }
}
