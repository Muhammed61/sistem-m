# Sistem M

Android için uygulama kilidi. Seçtiğiniz uygulamalar (Instagram, Play Store, Facebook vb.) açıldığında önce PIN ekranı gelir; doğru PIN girilince uygulama açılır.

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
