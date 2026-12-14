<p align="center">
  <img src="logo.svg" width="120" alt="Sistem M logosu">
</p>

<h1 align="center">Sistem M</h1>

<p align="center">
  Android için uygulama kilidi. Seçtiğiniz uygulamalar (Instagram, Play Store, Facebook vb.) açıldığında önce PIN ekranı gelir; doğru PIN girilince uygulama açılır.
</p>

<p align="center">
  <a href="https://github.com/Muhammed61/sistem-m/releases/latest/download/sistem-m.apk">
    <img src="https://img.shields.io/badge/%C4%B0ndir-APK-3D6BF5?style=for-the-badge&logo=android&logoColor=white" alt="APK indir">
  </a>
  <a href="https://github.com/Muhammed61/sistem-m/releases">
    <img src="https://img.shields.io/github/v/release/Muhammed61/sistem-m?style=for-the-badge&label=S%C3%BCr%C3%BCm&color=2443B8" alt="Son sürüm">
  </a>
</p>

## Kurulum
1. Yukarıdaki **İndir APK** butonuna dokunarak `sistem-m.apk` dosyasını telefonunuza indirin.
2. Dosyayı açın. Telefon "bilinmeyen kaynaklardan yükleme" izni isterse, tarayıcınıza veya dosya yöneticinize bu izni verin.
3. Uygulamayı açın, PIN belirleyin ve ekrandaki adımları izleyin (aşağıdaki "Kurulumdan sonra" bölümü).

> Gereksinim: Android 8.0 veya üzeri.

## Özellikler
- 4-6 haneli PIN, isteğe bağlı parmak izi
- Kilitli uygulama, ana ekrana dönünce veya ekran kapanınca yeniden kilitlenir
- 5 yanlış denemede 30 saniye bekleme
- Ayarlar ve paket yükleyici de kilitlenebilir (kilidin kapatılmasını ve uygulama silinmesini engeller)
- PIN telefonda şifrelenmiş (PBKDF2) saklanır, internet izni yoktur

## Yapı
- `lib/` — Flutter arayüzü (PIN kurulumu, uygulama listesi, ayarlar)
- `android/app/src/main/kotlin/com/sistemm/sistem_m/`
  - `AppLockService.kt` — açılan uygulamayı izleyen erişilebilirlik servisi
  - `LockActivity.kt` — kilitli uygulamanın önüne gelen PIN ekranı
  - `LockStore.kt` — PIN ve ayarların saklanması
  - `MainActivity.kt` — Flutter ↔ Android köprüsü (`sistem_m/native` kanalı)

## Derleme
```
flutter build apk --release
```
APK: `build/app/outputs/flutter-apk/app-release.apk`

## Kurulumdan sonra
1. Uygulamayı açıp PIN belirleyin.
2. Android 13+ için: Uygulama bilgisi > ⋮ > "Kısıtlı ayarlara izin ver".
3. Erişilebilirlik ayarlarından Sistem M'yi açın.
4. Pil kısıtlamasını kaldırın (uygulama içindeki karttan).
