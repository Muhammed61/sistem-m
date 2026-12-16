import 'package:material_ui/material_ui.dart';

import '../native.dart';
import '../update.dart';
import '../widgets/common.dart';
import '../widgets/update_widgets.dart';
import 'settings_screen.dart';

/// Ana ekran: kilit durumu, izin rehberi ve uygulama listesi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<AppInfo>? _apps;
  Set<String> _locked = {};
  LockStatus? _status;
  String _query = '';
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Ayarlardan dönünce izin durumunu yenile.
    if (state == AppLifecycleState.resumed) {
      _loadStatus();
      updater.maybeCheck();
    }
  }

  Future<void> _loadAll() async {
    await _loadStatus();
    try {
      final apps = await Native.getApps();
      final locked = await Native.getLockedApps();
      if (!mounted) return;
      setState(() {
        _apps = apps;
        _locked = locked;
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = '$e');
    }
  }

  Future<void> _loadStatus() async {
    final s = await Native.getStatus();
    if (mounted) setState(() => _status = s);
  }

  Future<void> _toggle(AppInfo app, bool value) async {
    setState(
      () => value ? _locked.add(app.package) : _locked.remove(app.package),
    );
    await Native.setAppLocked(app.package, value);
  }

  /// Kaldırma ekranlarını kilitler, gerekirse cihaz yöneticisi iznini ister.
  Future<void> _completeProtection(LockStatus s) async {
    if (s.missingProtection(_locked).isNotEmpty) {
      await Native.protectUninstall();
      final locked = await Native.getLockedApps();
      if (mounted) setState(() => _locked = locked);
    }
    if (!s.deviceAdmin) await Native.requestDeviceAdmin();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    _loadStatus();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            AppLogo(size: 34),
            SizedBox(width: 12),
            Text('Sistem M', style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Ayarlar',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(
                children: [
                  const UpdateCard(),
                  if (status != null) ..._statusCards(status),
                  _searchField(),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            ..._appListSlivers(),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  // ---------------- Durum kartları ----------------

  List<Widget> _statusCards(LockStatus s) {
    final cards = <Widget>[];

    if (!s.accessibility) {
      cards.add(_ServiceOffCard(status: s));
    } else if (!s.enabled) {
      cards.add(
        _InfoCard(
          icon: Icons.lock_open_rounded,
          color: AppColors.warning,
          title: 'Kilit geçici olarak kapalı',
          text: 'Kilitli uygulamalar şu an PIN sormadan açılıyor.',
          action: FilledButton(
            onPressed: () async {
              await Native.setEnabled(true);
              _loadStatus();
            },
            child: const Text('Kilidi aç'),
          ),
        ),
      );
    } else {
      // Kilitli liste yüklenmeden "eksik" demeyelim.
      final missing = _apps == null
          ? const <String>[]
          : s.missingProtection(_locked);
      final protectedFully = missing.isEmpty && s.deviceAdmin;
      cards.add(
        _InfoCard(
          icon: Icons.verified_user_rounded,
          color: AppColors.success,
          title: 'Koruma açık',
          text:
              (_locked.isEmpty
                  ? 'Aşağıdan kilitlemek istediğiniz uygulamaları seçin.'
                  : '${_locked.length} uygulama kilitli. Açıldıklarında PIN sorulacak.') +
              (protectedFully ? ' Sistem M, PIN olmadan kaldırılamaz.' : ''),
        ),
      );
      if (_apps != null && !protectedFully) {
        cards.add(
          _InfoCard(
            icon: Icons.delete_forever_rounded,
            color: AppColors.danger,
            title: 'Kaldırma koruması eksik',
            text: [
              if (missing.isNotEmpty)
                'Ayarlar ve paket yükleyici kilitli değil: biri Sistem M\'yi '
                    'kaldırabilir ya da kilidi kapatabilir.',
              if (!s.deviceAdmin)
                'Cihaz yöneticisi izni kapalı. Açılırsa Sistem M, '
                    'Play Store ya da ana ekrandan da kaldırılamaz.',
            ].join(' '),
            action: FilledButton(
              onPressed: () => _completeProtection(s),
              child: const Text('Korumayı tamamla'),
            ),
          ),
        );
      }
    }

    if (!s.battery) {
      cards.add(
        _InfoCard(
          icon: Icons.battery_alert_rounded,
          color: AppColors.warning,
          title: 'Pil kısıtlamasını kaldırın',
          text:
              'Telefon pil tasarrufu için kilidi arka planda kapatabilir. '
              'Kilidin her zaman çalışması için Sistem M\'ye "kısıtlama yok" izni verin.',
          action: OutlinedButton(
            onPressed: Native.requestIgnoreBattery,
            child: const Text('İzin ver'),
          ),
        ),
      );
    }

    if (s.accessibility && s.manufacturer.contains('xiaomi')) {
      cards.add(
        const _InfoCard(
          icon: Icons.info_outline_rounded,
          color: AppColors.brand,
          title: 'Xiaomi / Redmi için',
          text:
              'Kilit ekranı görünmüyorsa: Ayarlar > Uygulamalar > Sistem M > Diğer izinler > '
              '"Arka planda çalışırken açılır pencereleri göster" iznini açın.',
        ),
      );
    }

    return [
      for (final c in cards)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
    ];
  }

  Widget _searchField() {
    return TextField(
      onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
      decoration: InputDecoration(
        hintText: 'Uygulama ara',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ---------------- Uygulama listesi ----------------

  List<Widget> _appListSlivers() {
    if (_loadError != null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Uygulamalar yüklenemedi: $_loadError',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ];
    }
    final apps = _apps;
    if (apps == null) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ];
    }

    final filtered = apps
        .where(
          (a) =>
              _query.isEmpty ||
              a.name.toLowerCase().contains(_query) ||
              a.package.contains(_query),
        )
        .toList();
    final locked = filtered.where((a) => _locked.contains(a.package)).toList();
    final others = filtered.where((a) => !_locked.contains(a.package)).toList();

    final suggestions = _query.isEmpty
        ? others
              .where(
                (a) =>
                    a.special ||
                    _isSettings(a.package) ||
                    (_status?.protectPackages.contains(a.package) ?? false),
              )
              .toList()
        : <AppInfo>[];
    final rest = others.where((a) => !suggestions.contains(a)).toList();

    return [
      if (locked.isNotEmpty) ...[
        _header('Kilitli uygulamalar', locked.length),
        _list(locked),
      ],
      if (suggestions.isNotEmpty) ...[
        _header(
          'Önerilen',
          null,
          note: 'Bunları da kilitlerseniz kimse kilidi kapatamaz ya da uygulama silemez.',
        ),
        _list(suggestions),
      ],
      _header(
        locked.isEmpty && suggestions.isEmpty
            ? 'Uygulamalar'
            : 'Diğer uygulamalar',
        rest.length,
      ),
      if (rest.isEmpty)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Sonuç yok',
                style: TextStyle(color: AppColors.textDim),
              ),
            ),
          ),
        )
      else
        _list(rest),
    ];
  }

  bool _isSettings(String pkg) =>
      pkg == 'com.android.settings' || pkg.endsWith('.settings');

  Widget _header(String title, int? count, {String? note}) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              count == null ? title : '$title ($count)',
              style: const TextStyle(
                color: AppColors.textDim,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(
                note,
                style: const TextStyle(color: AppColors.textDim, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _list(List<AppInfo> apps) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        sliver: SliverList.separated(
          itemCount: apps.length,
          separatorBuilder: (_, _) => const Divider(
            height: 1,
            indent: 72,
            color: AppColors.surfaceHigh,
          ),
          itemBuilder: (_, i) => _AppTile(
            app: apps[i],
            locked: _locked.contains(apps[i].package),
            onChanged: (v) => _toggle(apps[i], v),
          ),
        ),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({
    required this.app,
    required this.locked,
    required this.onChanged,
  });

  final AppInfo app;
  final bool locked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: app.icon == null
          ? const Icon(Icons.android, size: 40)
          : Image.memory(
              app.icon!,
              width: 40,
              height: 40,
              gaplessPlayback: true,
            ),
      title: Text(app.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        app.package,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.textDim, fontSize: 12),
      ),
      trailing: Switch(value: locked, onChanged: onChanged),
      onTap: () => onChanged(!locked),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
    this.action,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(text, style: const TextStyle(color: AppColors.textDim)),
                  if (action != null) ...[const SizedBox(height: 10), action!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Erişilebilirlik servisi kapalıyken gösterilen adım adım rehber.
class _ServiceOffCard extends StatelessWidget {
  const _ServiceOffCard({required this.status});

  final LockStatus status;

  @override
  Widget build(BuildContext context) {
    final restricted = status.sdk >= 33; // Android 13+

    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: AppColors.danger.withValues(alpha: 0.2),
            child: Text(
              '$n',
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.danger.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.gpp_maybe_rounded, color: AppColors.danger),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Kilit servisi kapalı',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Uygulamaların kilitlenebilmesi için Sistem M\'nin erişilebilirlik servisini açmanız gerekiyor.',
              style: TextStyle(color: AppColors.textDim),
            ),
            const SizedBox(height: 14),
            if (restricted) ...[
              step(
                1,
                'Önce "Uygulama bilgisi"ni açın, sağ üstteki ⋮ menüsünden '
                '"Kısıtlı ayarlara izin ver"e dokunun. (Bu seçenek yoksa bu adımı atlayın.)',
              ),
              step(
                2,
                '"Erişilebilirlik ayarları"nı açın, "Yüklü uygulamalar" altından '
                'Sistem M\'yi bulun ve açın.',
              ),
            ] else
              step(
                1,
                '"Erişilebilirlik ayarları"nı açın, Sistem M\'yi bulun ve açın.',
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (restricted)
                  OutlinedButton.icon(
                    onPressed: Native.openAppDetails,
                    icon: const Icon(Icons.info_outline, size: 18),
                    label: const Text('Uygulama bilgisi'),
                  ),
                FilledButton.icon(
                  onPressed: Native.openAccessibilitySettings,
                  icon: const Icon(Icons.accessibility_new_rounded, size: 18),
                  label: const Text('Erişilebilirlik ayarları'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
