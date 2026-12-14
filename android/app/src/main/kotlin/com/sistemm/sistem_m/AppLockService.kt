package com.sistemm.sistem_m

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.inputmethod.InputMethodManager

/**
 * Ön plana gelen uygulamayı izler. Kilitli bir uygulama açıldığında
 * üstüne PIN ekranını (LockActivity) getirir.
 */
class AppLockService : AccessibilityService() {

    private var homePackages: Set<String> = emptySet()
    private var keyboardPackages: Set<String> = emptySet()
    private var systemPackagesLoadedAt = 0L

    private val screenOffReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            // Ekran kapanınca tüm kilitler yeniden devreye girer.
            LockSession.clear()
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        loadSystemPackages()
        val filter = IntentFilter(Intent.ACTION_SCREEN_OFF)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(screenOffReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(screenOffReceiver, filter)
        }
    }

    override fun onDestroy() {
        try { unregisterReceiver(screenOffReceiver) } catch (_: Exception) {}
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return

        if (pkg == packageName) return          // Kendi ekranlarımız (kilit ekranı dahil)
        if (pkg in IGNORED_PACKAGES) return     // Bildirim paneli, paylaş menüsü vb.

        if (SystemClock.elapsedRealtime() - systemPackagesLoadedAt > 60_000) loadSystemPackages()
        if (pkg in keyboardPackages) return

        if (pkg in homePackages) {
            // Ana ekrana dönüldü: açılmış uygulamalar tekrar kilitlenir.
            LockSession.clear()
            return
        }

        if (!LockStore.isEnabled(this) || !LockStore.hasPin(this)) return
        if (pkg !in LockStore.lockedApps(this)) return
        if (LockSession.isUnlocked(pkg)) return

        showLockScreen(pkg)
    }

    override fun onInterrupt() {}

    private fun showLockScreen(pkg: String) {
        val intent = Intent(this, LockActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_NO_ANIMATION or
                    Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS
            )
            putExtra(LockActivity.EXTRA_PACKAGE, pkg)
        }
        startActivity(intent)
    }

    private fun loadSystemPackages() {
        systemPackagesLoadedAt = SystemClock.elapsedRealtime()

        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        @Suppress("DEPRECATION")
        homePackages = packageManager
            .queryIntentActivities(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
            .map { it.activityInfo.packageName }
            .filter { it != "com.android.settings" } // Bazı cihazlarda ayarlar "ana ekran" gibi görünür
            .toSet()

        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
        keyboardPackages = imm.enabledInputMethodList.map { it.packageName }.toSet()
    }

    companion object {
        private val IGNORED_PACKAGES = setOf(
            "com.android.systemui",
            "android",
        )
    }
}
