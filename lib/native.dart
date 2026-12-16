import 'package:flutter/services.dart';

/// Telefonda kurulu, kilitlenebilir bir uygulama.
class AppInfo {
  const AppInfo({
    required this.package,
    required this.name,
    required this.icon,
    required this.system,
    required this.special,
  });

  final String package;
  final String name;
  final Uint8List? icon;
  final bool system;

  /// Ana ekranda görünmeyen ama kilitlenebilen özel paket (ör. paket yükleyici).
  final bool special;

  factory AppInfo.fromMap(Map<dynamic, dynamic> m) => AppInfo(
    package: m['package'] as String,
    name: m['name'] as String,
    icon: m['icon'] as Uint8List?,
    system: m['system'] as bool? ?? false,
    special: m['special'] as bool? ?? false,
  );
}

class PinResult {
  const PinResult({
    required this.ok,
    required this.lockoutMs,
    required this.attemptsLeft,
  });

  final bool ok;
  final int lockoutMs;
  final int attemptsLeft;
}

class LockStatus {
  const LockStatus({
    required this.accessibility,
    required this.battery,
    required this.enabled,
    required this.biometric,
    required this.biometricAvailable,
    required this.sdk,
    required this.manufacturer,
    required this.deviceAdmin,
    required this.protectPackages,
  });

  /// Erişilebilirlik servisi açık mı (kilit çalışıyor mu)?
  final bool accessibility;

  /// Pil kısıtlaması kaldırılmış mı?
  final bool battery;

  /// Kullanıcı kilidi geçici olarak kapattı mı?
  final bool enabled;
  final bool biometric;
  final bool biometricAvailable;
  final int sdk;
  final String manufacturer;

  /// Cihaz yöneticisi açık mı (Sistem M doğrudan kaldırılamaz)?
  final bool deviceAdmin;

  /// Kilitlenmesi gereken kaldırma/ayar ekranları (paket yükleyici, Ayarlar...).
  final List<String> protectPackages;

  /// Kaldırma korumasında eksik kalan paketler.
  List<String> missingProtection(Set<String> locked) =>
      protectPackages.where((p) => !locked.contains(p)).toList();

  factory LockStatus.fromMap(Map<dynamic, dynamic> m) => LockStatus(
    accessibility: m['accessibility'] as bool,
    battery: m['battery'] as bool,
    enabled: m['enabled'] as bool,
    biometric: m['biometric'] as bool,
    biometricAvailable: m['biometricAvailable'] as bool,
    sdk: m['sdk'] as int,
    manufacturer: m['manufacturer'] as String,
    deviceAdmin: m['deviceAdmin'] as bool? ?? false,
    protectPackages:
        (m['protectPackages'] as List?)?.cast<String>() ?? const [],
  );
}

/// Android tarafındaki (Kotlin) kilit sistemiyle konuşan köprü.
class Native {
  Native._();

  static const _ch = MethodChannel('sistem_m/native');

  /// Sistem ayarları açılırken uygulamanın kendini kilitlememesi için.
  static bool leavingForSettings = false;

  static Future<List<AppInfo>> getApps() async {
    final list =
        await _ch.invokeListMethod<Map<dynamic, dynamic>>('getApps') ?? [];
    return list.map(AppInfo.fromMap).toList();
  }

  static Future<Set<String>> getLockedApps() async {
    final list = await _ch.invokeListMethod<String>('getLockedApps') ?? [];
    return list.toSet();
  }

  static Future<void> setAppLocked(String package, bool locked) =>
      _ch.invokeMethod('setAppLocked', {'package': package, 'locked': locked});

  static Future<bool> hasPin() async =>
      await _ch.invokeMethod<bool>('hasPin') ?? false;

  static Future<int> pinLength() async =>
      await _ch.invokeMethod<int>('pinLength') ?? 4;

  static Future<void> setPin(String pin) =>
      _ch.invokeMethod('setPin', {'pin': pin});

  static Future<PinResult> verifyPin(String pin) async {
    final m =
        await _ch.invokeMapMethod<String, dynamic>('verifyPin', {'pin': pin}) ??
        {};
    return PinResult(
      ok: m['ok'] as bool? ?? false,
      lockoutMs: m['lockoutMs'] as int? ?? 0,
      attemptsLeft: m['attemptsLeft'] as int? ?? 0,
    );
  }

  static Future<int> lockoutRemaining() async =>
      await _ch.invokeMethod<int>('lockoutRemaining') ?? 0;

  static Future<LockStatus> getStatus() async => LockStatus.fromMap(
    await _ch.invokeMethod<Map<dynamic, dynamic>>('getStatus') ?? {},
  );

  static Future<void> setEnabled(bool value) =>
      _ch.invokeMethod('setEnabled', {'value': value});

  static Future<void> setBiometric(bool value) =>
      _ch.invokeMethod('setBiometric', {'value': value});

  static Future<bool> authenticate(String title) async =>
      await _ch.invokeMethod<bool>('authenticate', {'title': title}) ?? false;

  /// Paket yükleyici ve Ayarlar gibi kaldırma ekranlarını kilitler.
  static Future<void> protectUninstall() =>
      _ch.invokeMethod('protectUninstall');

  static Future<void> requestDeviceAdmin() => _leave('requestDeviceAdmin');

  static Future<void> removeDeviceAdmin() =>
      _ch.invokeMethod('removeDeviceAdmin');

  static Future<void> allowInstaller() => _ch.invokeMethod('allowInstaller');

  static Future<void> openAccessibilitySettings() =>
      _leave('openAccessibilitySettings');

  static Future<void> openAppDetails() => _leave('openAppDetails');

  static Future<void> requestIgnoreBattery() => _leave('requestIgnoreBattery');

  static Future<void> _leave(String method) {
    leavingForSettings = true;
    return _ch.invokeMethod(method);
  }
}
