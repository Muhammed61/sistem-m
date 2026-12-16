package com.sistemm.sistem_m

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.text.Collator
import java.util.Locale
import java.util.concurrent.Executors

/** Flutter arayüzü ile Android tarafı arasındaki köprü ("sistem_m/native" kanalı). */
class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val CHANNEL = "sistem_m/native"
        private const val ICON_SIZE = 96

        /** Kilitlenebilen ama ana ekranda görünmeyen sistem paketleri (uygulama silme/kurma ekranı). */
        private val INSTALLER_PACKAGES = listOf(
            "com.google.android.packageinstaller",
            "com.android.packageinstaller",
            "com.samsung.android.packageinstaller",
            "com.miui.packageinstaller",
        )

        /** Xiaomi'de uygulama kaldırma ekranları "Güvenlik" uygulamasının içindedir. */
        private const val MIUI_SECURITY = "com.miui.securitycenter"
    }

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val ctx = applicationContext
            when (call.method) {
                "getApps" -> background(result) { loadApps() }
                "getLockedApps" -> result.success(LockStore.lockedApps(ctx).toList())
                "setAppLocked" -> {
                    LockStore.setAppLocked(ctx, call.argument<String>("package")!!, call.argument<Boolean>("locked")!!)
                    result.success(null)
                }
                "hasPin" -> result.success(LockStore.hasPin(ctx))
                "pinLength" -> result.success(LockStore.pinLength(ctx))
                "setPin" -> background(result) { LockStore.setPin(ctx, call.argument<String>("pin")!!); null }
                "verifyPin" -> background(result) {
                    val r = LockStore.verifyPin(ctx, call.argument<String>("pin")!!)
                    mapOf("ok" to r.ok, "lockoutMs" to r.lockoutMs, "attemptsLeft" to r.attemptsLeft)
                }
                "lockoutRemaining" -> result.success(LockStore.lockoutRemaining(ctx))
                "getStatus" -> result.success(status())
                "setEnabled" -> {
                    LockStore.setEnabled(ctx, call.argument<Boolean>("value")!!); result.success(null)
                }
                "setBiometric" -> {
                    LockStore.setBiometricEnabled(ctx, call.argument<Boolean>("value")!!); result.success(null)
                }
                "openAccessibilitySettings" -> {
                    openSettings(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)); result.success(null)
                }
                "openAppDetails" -> {
                    openSettings(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "requestIgnoreBattery" -> {
                    @Suppress("BatteryLife")
                    val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                    openSettings(i)
                    result.success(null)
                }
                "protectUninstall" -> {
                    // Sistem M'nin kaldırılabileceği ekranların hepsini kilitle.
                    protectionPackages().forEach { LockStore.setAppLocked(ctx, it, true) }
                    result.success(null)
                }
                "requestDeviceAdmin" -> {
                    val i = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN)
                        .putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, AdminReceiver.component(this))
                        .putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, getString(R.string.admin_explanation))
                    openSettings(i)
                    result.success(null)
                }
                "removeDeviceAdmin" -> {
                    devicePolicy().removeActiveAdmin(AdminReceiver.component(this))
                    result.success(null)
                }
                "allowInstaller" -> {
                    // Paket yükleyici kilitliyse, Sistem M'nin kendi güncellemesi için PIN sorulmasın.
                    INSTALLER_PACKAGES.forEach { LockSession.unlock(it) }
                    result.success(null)
                }
                "authenticate" -> authenticate(result, call.argument<String>("title") ?: getString(R.string.app_name))
                else -> result.notImplemented()
            }
        }
    }

    private fun background(result: MethodChannel.Result, block: () -> Any?) {
        worker.execute {
            try {
                val value = block()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("native_error", e.message, null) }
            }
        }
    }

    // ---------------- Uygulama listesi ----------------

    private fun loadApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val launcherIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)

        @Suppress("DEPRECATION")
        val resolved = pm.queryIntentActivities(launcherIntent, 0)

        val apps = mutableMapOf<String, Map<String, Any?>>()
        for (ri in resolved) {
            val pkg = ri.activityInfo.packageName
            if (pkg == packageName || apps.containsKey(pkg)) continue
            val ai = ri.activityInfo.applicationInfo
            apps[pkg] = mapOf(
                "package" to pkg,
                "name" to ri.loadLabel(pm).toString(),
                "icon" to iconBytes(ri.loadIcon(pm)),
                "system" to ((ai.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                "special" to false,
            )
        }

        for (pkg in INSTALLER_PACKAGES) {
            if (apps.containsKey(pkg)) continue
            try {
                val ai = pm.getApplicationInfo(pkg, 0)
                apps[pkg] = mapOf(
                    "package" to pkg,
                    "name" to getString(R.string.installer_label),
                    "icon" to iconBytes(pm.getApplicationIcon(ai)),
                    "system" to true,
                    "special" to true,
                )
            } catch (_: PackageManager.NameNotFoundException) {}
        }

        // Kaldırma koruması bunu kilitlediği için listede görünmesi gerekir.
        if (!apps.containsKey(MIUI_SECURITY) && isInstalled(MIUI_SECURITY)) {
            val ai = pm.getApplicationInfo(MIUI_SECURITY, 0)
            apps[MIUI_SECURITY] = mapOf(
                "package" to MIUI_SECURITY,
                "name" to pm.getApplicationLabel(ai).toString(),
                "icon" to iconBytes(pm.getApplicationIcon(ai)),
                "system" to true,
                "special" to true,
            )
        }

        val collator = Collator.getInstance(Locale.forLanguageTag("tr"))
        return apps.values.sortedWith { a, b -> collator.compare(a["name"] as String, b["name"] as String) }
    }

    private fun iconBytes(d: Drawable): ByteArray {
        val bmp = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        d.setBounds(0, 0, ICON_SIZE, ICON_SIZE)
        d.draw(canvas)
        return ByteArrayOutputStream().use {
            bmp.compress(Bitmap.CompressFormat.PNG, 100, it)
            bmp.recycle()
            it.toByteArray()
        }
    }

    // ---------------- Durum ve izinler ----------------

    private fun status(): Map<String, Any> {
        val pm = getSystemService(POWER_SERVICE) as PowerManager
        return mapOf(
            "accessibility" to isAccessibilityEnabled(),
            "battery" to pm.isIgnoringBatteryOptimizations(packageName),
            "enabled" to LockStore.isEnabled(this),
            "biometric" to LockStore.isBiometricEnabled(this),
            "biometricAvailable" to biometricAvailable(),
            "sdk" to Build.VERSION.SDK_INT,
            "manufacturer" to Build.MANUFACTURER.lowercase(Locale.ROOT),
            "deviceAdmin" to devicePolicy().isAdminActive(AdminReceiver.component(this)),
            "protectPackages" to protectionPackages(),
        )
    }

    private fun devicePolicy() = getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager

    private fun isInstalled(pkg: String): Boolean = try {
        packageManager.getApplicationInfo(pkg, 0); true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    /**
     * Kilitlenmezse Sistem M'nin kaldırılabileceği ya da kilit servisinin
     * kapatılabileceği ekranlar: paket yükleyici, Ayarlar (Xiaomi'de Güvenlik).
     */
    private fun protectionPackages(): List<String> {
        val settings = Intent(Settings.ACTION_SETTINGS).resolveActivity(packageManager)?.packageName
            ?: "com.android.settings"
        return (INSTALLER_PACKAGES + settings + MIUI_SECURITY).distinct().filter { isInstalled(it) }
    }

    private fun isAccessibilityEnabled(): Boolean {
        val expected = ComponentName(this, AppLockService::class.java)
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            ?: return false
        return enabled.split(':').any { ComponentName.unflattenFromString(it) == expected }
    }

    /** Ayarlar kilitliyse, Sistem M'den açılan ayar ekranı için tekrar PIN sorulmaz. */
    private fun openSettings(intent: Intent) {
        intent.resolveActivity(packageManager)?.packageName?.let { LockSession.unlock(it) }
        try {
            startActivity(intent)
        } catch (_: Exception) {
            startActivity(Intent(Settings.ACTION_SETTINGS))
        }
    }

    // ---------------- Parmak izi ----------------

    private fun biometricAvailable(): Boolean =
        BiometricManager.from(this).canAuthenticate(BIOMETRIC_WEAK) == BiometricManager.BIOMETRIC_SUCCESS

    private fun authenticate(result: MethodChannel.Result, title: String) {
        if (!biometricAvailable()) { result.success(false); return }
        var answered = false
        fun answer(ok: Boolean) { if (!answered) { answered = true; result.success(ok) } }

        val prompt = BiometricPrompt(
            this,
            ContextCompat.getMainExecutor(this),
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult) {
                    LockStore.resetFailures(applicationContext)
                    answer(true)
                }
                override fun onAuthenticationError(code: Int, msg: CharSequence) = answer(false)
            }
        )
        prompt.authenticate(
            BiometricPrompt.PromptInfo.Builder()
                .setTitle(title)
                .setSubtitle(getString(R.string.lock_biometric_subtitle))
                .setNegativeButtonText(getString(R.string.lock_use_pin))
                .setAllowedAuthenticators(BIOMETRIC_WEAK)
                .build()
        )
    }
}
