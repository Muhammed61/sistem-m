import 'package:material_ui/material_ui.dart';

import '../native.dart';
import '../widgets/common.dart';
import '../widgets/update_widgets.dart';
import 'setup_pin_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  LockStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Cihaz yöneticisi ekranından dönünce durumu yenile.
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _setDeviceAdmin(bool value) async {
    if (value) {
      await Native.requestDeviceAdmin();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kaldırma korumasını kapat?'),
        content: const Text(
          'Kapatırsanız Sistem M ana ekrandan veya Play Store\'dan kaldırılabilir. '
          'Sistem M\'yi kendiniz kaldırmak istiyorsanız önce bunu kapatın.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await Native.removeDeviceAdmin();
    // Android izni hemen değil, birkaç an sonra kaldırır.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    _load();
  }

  Future<void> _load() async {
    final s = await Native.getStatus();
    if (mounted) setState(() => _status = s);
  }

  Future<void> _setBiometric(bool value) async {
    if (value) {
      // Açmadan önce parmak izinin gerçekten çalıştığını doğrula.
      final ok = await Native.authenticate('Parmak izini etkinleştir');
      if (!ok) return;
    }
    await Native.setBiometric(value);
    _load();
  }

  void _changePin() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => SetupPinScreen(
          isChange: true,
          onDone: () {
            Navigator.of(ctx).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('PIN kodu değiştirildi')),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _section([
                  SwitchListTile(
                    title: const Text('Uygulama kilidi'),
                    subtitle: Text(
                      s.enabled
                          ? 'Kilitli uygulamalar PIN ile açılır'
                          : 'Kilit geçici olarak kapalı',
                      style: const TextStyle(color: AppColors.textDim),
                    ),
                    value: s.enabled,
                    onChanged: (v) async {
                      await Native.setEnabled(v);
                      _load();
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Parmak izi ile aç'),
                    subtitle: Text(
                      s.biometricAvailable
                          ? 'PIN yerine parmak izi de kullanılabilir'
                          : 'Telefonda kayıtlı parmak izi / yüz tanıma yok',
                      style: const TextStyle(color: AppColors.textDim),
                    ),
                    value: s.biometric && s.biometricAvailable,
                    onChanged: s.biometricAvailable ? _setBiometric : null,
                  ),
                  ListTile(
                    leading: const Icon(Icons.pin_outlined),
                    title: const Text('PIN kodunu değiştir'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _changePin,
                  ),
                ]),
                const SizedBox(height: 16),
                _section([
                  ListTile(
                    leading: Icon(
                      s.accessibility
                          ? Icons.check_circle
                          : Icons.error_outline,
                      color: s.accessibility
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                    title: const Text('Kilit servisi (erişilebilirlik)'),
                    subtitle: Text(
                      s.accessibility ? 'Açık' : 'Kapalı',
                      style: const TextStyle(color: AppColors.textDim),
                    ),
                    onTap: Native.openAccessibilitySettings,
                  ),
                  ListTile(
                    leading: Icon(
                      s.battery ? Icons.check_circle : Icons.error_outline,
                      color: s.battery ? AppColors.success : AppColors.warning,
                    ),
                    title: const Text('Pil kısıtlaması'),
                    subtitle: Text(
                      s.battery
                          ? 'Kısıtlama yok'
                          : 'Kısıtlı — kilit kapanabilir',
                      style: const TextStyle(color: AppColors.textDim),
                    ),
                    onTap: s.battery ? null : Native.requestIgnoreBattery,
                  ),
                ]),
                const SizedBox(height: 16),
                _section([
                  SwitchListTile(
                    title: const Text('Kaldırma koruması'),
                    subtitle: Text(
                      s.deviceAdmin
                          ? 'Sistem M doğrudan kaldırılamaz'
                          : 'Kapalı — Sistem M kaldırılabilir',
                      style: const TextStyle(color: AppColors.textDim),
                    ),
                    value: s.deviceAdmin,
                    onChanged: _setDeviceAdmin,
                  ),
                ]),
                const SizedBox(height: 16),
                _section([const UpdateTile()]),
                const SizedBox(height: 24),
                const _HowItWorks(),
              ],
            ),
    );
  }

  Widget _section(List<Widget> children) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: AppColors.textDim, height: 1.5);
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nasıl çalışır?', style: TextStyle(fontWeight: FontWeight.w600)),
          SizedBox(height: 8),
          Text(
            '• Kilitli bir uygulamayı açtığınızda önce PIN ekranı gelir.\n'
            '• PIN\'i girdikten sonra uygulama, ana ekrana dönene ya da ekran kapanana kadar açık kalır.\n'
            '• 5 yanlış denemeden sonra 30 saniye beklemeniz gerekir.\n'
            '• Ayarlar ve paket yükleyici kilitliyken, kaldırma koruması da açıksa '
            'Sistem M PIN girilmeden kaldırılamaz. Kendiniz kaldırmak isterseniz '
            'önce buradan kaldırma korumasını kapatın.\n'
            '• PIN kodunuz telefonda şifrelenmiş olarak saklanır ve hiçbir yere gönderilmez. '
            'Uygulama internete yalnızca GitHub\'da yeni sürüm olup olmadığına bakmak için bağlanır.',
            style: style,
          ),
        ],
      ),
    );
  }
}
