// Адаптивна навігація користувача та бокове меню.
part of '../pantry_app.dart';

class HomeScreen extends StatefulWidget {
  final AuthUser user;
  final AuthRepository repository;

  const HomeScreen({super.key, required this.user, required this.repository});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool isProfileSelected = false;
  String selectedSectionKey = 'home';
  GlobalKey<NavigatorState> _contentNavigatorKey = GlobalKey<NavigatorState>();

  String get userName => widget.user.displayName.isEmpty
      ? widget.user.email
      : widget.user.displayName;
  String get userEmail => widget.user.email;

  @override
  void initState() {
    super.initState();
    unawaited(_logAnalyticsEvent('home_screen_opened'));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          _showAppMessage(context, 'Сеанс відновлено або вхід виконано.'),
        );
      }
    });
  }

  void _openProfile() {
    if (!isProfileSelected) {
      unawaited(_logAnalyticsEvent('profile_opened'));
    }
    setState(() => isProfileSelected = true);
  }

  void _selectSection(_HomeSection section) {
    setState(() {
      selectedSectionKey = section.key;
      isProfileSelected = false;
      _contentNavigatorKey = GlobalKey<NavigatorState>();
    });
    if (section.key == 'all-stock') {
      unawaited(_logAnalyticsEvent('products_list_opened'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pantries = context.watch<PantryProvider>().pantries;
    final profile = context.watch<ProfileProvider?>()?.profile;
    final photoUrl = profile == null ? widget.user.photoUrl : profile.photoUrl;
    final sections = [
      const _HomeSection('home', 'Головна', Icons.home_outlined),
      const _HomeSection('pantries', 'Комори', Icons.kitchen_outlined),
      const _HomeSection('all-stock', 'Усі запаси', Icons.inventory_2_outlined),
      for (final pantry in pantries)
        _HomeSection(
          'pantry:${pantry.id}',
          pantry.name,
          Icons.storage_outlined,
          pantryId: pantry.id,
        ),
      const _HomeSection('categories', 'Категорії', Icons.category_outlined),
      const _HomeSection('reminders', 'Нагадування', Icons.notifications_none),
    ];
    var selectedIndex = sections.indexWhere(
      (section) => section.key == selectedSectionKey,
    );
    if (selectedIndex < 0) selectedIndex = 0;
    final selectedSection = sections[selectedIndex];
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            Container(
              width: 205,
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Icon(Icons.kitchen, color: olive, size: 27),
                        SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            'Комора',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      itemCount: sections.length,
                      itemBuilder: (context, index) {
                        final section = sections[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 2,
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                              selected: selectedSectionKey == section.key,
                              selectedTileColor: lightOlive,
                              leading: Icon(
                                section.icon,
                                color: selectedSectionKey == section.key
                                    ? olive
                                    : Colors.grey.shade700,
                                size: 20,
                              ),
                              title: Text(
                                section.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: selectedSectionKey == section.key
                                      ? olive
                                      : Colors.black87,
                                  fontWeight: selectedSectionKey == section.key
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              onTap: () => _selectSection(section),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      leading: _UserAvatar(photoUrl: photoUrl),
                      title: const Text(
                        'Мій профіль',
                        style: TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(userName, style: TextStyle(fontSize: 11)),
                      onTap: () {
                        _openProfile();
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 65,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    color: Colors.white,
                    child: Row(
                      children: [
                        const Spacer(),
                        InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: _openProfile,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                userName,
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(width: 12),
                              _UserAvatar(photoUrl: photoUrl),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: isProfileSelected
                        ? ProfileContent(
                            user: widget.user,
                            repository: widget.repository,
                          )
                        : ClipRect(
                            child: Navigator(
                              key: _contentNavigatorKey,
                              onGenerateRoute: (settings) =>
                                  MaterialPageRoute<void>(
                                    settings: settings,
                                    builder: (_) => PantrySectionScreen(
                                      sectionKey: selectedSection.key,
                                      pantryId: selectedSection.pantryId,
                                      onOpenSection: (key) {
                                        final target = sections
                                            .where(
                                              (section) => section.key == key,
                                            )
                                            .firstOrNull;
                                        if (target != null) {
                                          _selectSection(target);
                                        }
                                      },
                                    ),
                                  ),
                            ),
                          ),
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

class _HomeSection {
  const _HomeSection(this.key, this.title, this.icon, {this.pantryId});

  final String key;
  final String title;
  final IconData icon;
  final String? pantryId;
}
