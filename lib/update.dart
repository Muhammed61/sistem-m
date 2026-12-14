// Uygulama içinden güncelleme.
//
// Yeni sürümler GitHub Actions tarafından derlenip Muhammed61/sistem-m deposunun Releases bölümüne konur.
// Her sürümün yanında bir mobil.json dosyası bulunur: son sürümü, APK adresini ve SHA256 özetini taşır.
// Uygulama "son sürüm"ün mobil.json'una bakar; yeni sürüm varsa kart gösterilir, dokununca APK indirilir,
// özeti tutarsa Android'in kurulum penceresi açılır (Play Store dışındaki uygulamalar sessizce kurulamaz).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'native.dart';

const repo = 'Muhammed61/sistem-m';
const manifestUrl =
    'https://github.com/$repo/releases/latest/download/mobil.json';
const checkEvery = Duration(minutes: 10);

List<int> _parts(String v) => [
  for (final m in RegExp(r'\d+').allMatches(v).take(3)) int.parse(m.group(0)!),
  0,
  0,
  0,
].take(3).toList();

/// a, b'den daha yeni bir sürüm mü? ("1.0.10" > "1.0.9")
bool isNewer(String a, String b) {
  final x = _parts(a), y = _parts(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] > y[i];
  }
  return false;
}

enum UpdateState {
  idle,
  checking,
  none,
  available,
  downloading,
  installing,
  error,
}

class Updater extends ChangeNotifier {
  String current = '';
  String latest = '';
  String notes = '';
  String _apk = '', _sha = '';
  UpdateState state = UpdateState.idle;
  int percent = 0;
  String message = '';
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  bool get available =>
      latest.isNotEmpty && isNewer(latest, current) && _apk.isNotEmpty;
  bool get busy =>
      state == UpdateState.checking ||
      state == UpdateState.downloading ||
      state == UpdateState.installing;

  Future<void> init() async {
    try {
      current = (await PackageInfo.fromPlatform()).version;
    } catch (_) {}
    notifyListeners();
    unawaited(check());
  }

  /// Uygulama öne geldiğinde: en sık 10 dakikada bir.
  void maybeCheck() {
    if (DateTime.now().difference(_last) > checkEvery) unawaited(check());
  }

  void _set(UpdateState s, {String msg = ''}) {
    state = s;
    message = msg;
    notifyListeners();
  }

  Future<void> check({bool manual = false}) async {
    if (busy) return;
    _last = DateTime.now();
    if (manual) _set(UpdateState.checking);
    try {
      final r = await http
          .get(
            Uri.parse(
              '$manifestUrl?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}',
            ),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 404) {
        _set(UpdateState.none, msg: 'Sistem M güncel (sürüm $current).');
        return;
      }
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      latest = j['version'] as String? ?? '';
      _apk = j['apk'] as String? ?? '';
      _sha = (j['sha256'] ?? '').toString().toLowerCase();
      notes = j['notes'] as String? ?? '';
      _set(
        available ? UpdateState.available : UpdateState.none,
        msg: available ? '' : 'Sistem M güncel (sürüm $current).',
      );
    } catch (_) {
      _set(
        manual
            ? UpdateState.error
            : (available ? UpdateState.available : UpdateState.idle),
        msg: manual
            ? 'Güncellemeler denetlenemedi; internet bağlantını kontrol et.'
            : '',
      );
    }
  }

  Future<void> install() async {
    if (!available || busy) return;
    if (!_apk.startsWith('https://github.com/$repo/releases/download/')) {
      _set(
        UpdateState.error,
        msg: 'Güncelleme adresi beklenen yerde değil; güvenlik için indirilmedi.',
      );
      return;
    }
    percent = 0;
    _set(UpdateState.downloading);
    // Paket yükleyici kilitliyse Sistem M'nin kendi güncellemesi için PIN sorulmasın.
    await Native.allowInstaller();
    try {
      OtaUpdate()
          .execute(
            _apk,
            destinationFilename: 'sistem-m-$latest.apk',
            sha256checksum: _sha.isEmpty ? null : _sha,
          )
          .listen(
            (e) {
              switch (e.status) {
                case OtaStatus.DOWNLOADING:
                  percent = int.tryParse(e.value ?? '') ?? percent;
                  notifyListeners();
                case OtaStatus.INSTALLING:
                case OtaStatus.INSTALLATION_DONE:
                  // Kurulum penceresi açılırken Sistem M kendini kilitlemesin.
                  Native.leavingForSettings = true;
                  _set(UpdateState.installing);
                case OtaStatus.CHECKSUM_ERROR:
                  _set(
                    UpdateState.error,
                    msg: 'İndirilen dosya doğrulanamadı (SHA256 tutmadı). Yeniden dene.',
                  );
                case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
                  _set(
                    UpdateState.error,
                    msg: 'Kurulum için izin gerekli: Ayarlar → Sistem M → "Bilinmeyen uygulamaları yükle" iznini aç.',
                  );
                case OtaStatus.CANCELED:
                  _set(UpdateState.available);
                default:
                  _set(
                    UpdateState.error,
                    msg: 'Güncelleme indirilemedi; biraz sonra yeniden dene.',
                  );
              }
            },
            onError: (_) => _set(
              UpdateState.error,
              msg: 'Güncelleme indirilemedi; biraz sonra yeniden dene.',
            ),
          );
    } catch (_) {
      _set(UpdateState.error, msg: 'Güncelleme başlatılamadı.');
    }
  }
}

final updater = Updater();
