package com.sistemm.sistem_m

import android.content.Context
import android.content.SharedPreferences
import android.util.Base64
import java.security.MessageDigest
import java.security.SecureRandom
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/**
 * Uygulamanın tüm kalıcı ayarları: PIN (yalnızca tuzlanmış hash olarak),
 * kilitli uygulama listesi, açık/kapalı durumu ve hatalı deneme sayacı.
 * Hem Flutter tarafı (MainActivity üzerinden) hem de kilit servisi bunu kullanır.
 */
object LockStore {
    private const val PREFS = "sistem_m_store"
    private const val KEY_HASH = "pin_hash"
    private const val KEY_SALT = "pin_salt"
    private const val KEY_LENGTH = "pin_length"
    private const val KEY_APPS = "locked_apps"
    private const val KEY_ENABLED = "lock_enabled"
    private const val KEY_BIOMETRIC = "biometric_enabled"
    private const val KEY_FAILS = "fail_count"
    private const val KEY_LOCKOUT_UNTIL = "lockout_until"

    const val MAX_ATTEMPTS = 5
    const val LOCKOUT_MS = 30_000L
    private const val ITERATIONS = 20_000

    data class PinResult(val ok: Boolean, val lockoutMs: Long, val attemptsLeft: Int)

    private fun prefs(c: Context): SharedPreferences =
        c.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ---- PIN ----

    fun hasPin(c: Context): Boolean = prefs(c).contains(KEY_HASH)

    fun pinLength(c: Context): Int = prefs(c).getInt(KEY_LENGTH, 4)

    fun setPin(c: Context, pin: String) {
        require(pin.length in 4..6 && pin.all { it.isDigit() }) { "PIN 4-6 haneli olmalı" }
        val salt = ByteArray(16).also { SecureRandom().nextBytes(it) }
        prefs(c).edit()
            .putString(KEY_HASH, encode(hash(pin, salt)))
            .putString(KEY_SALT, encode(salt))
            .putInt(KEY_LENGTH, pin.length)
            .putInt(KEY_FAILS, 0)
            .putLong(KEY_LOCKOUT_UNTIL, 0)
            .apply()
    }

    fun verifyPin(c: Context, pin: String): PinResult {
        val p = prefs(c)
        val wait = lockoutRemaining(c)
        if (wait > 0) return PinResult(false, wait, 0)

        val stored = p.getString(KEY_HASH, null) ?: return PinResult(false, 0, 0)
        val salt = decode(p.getString(KEY_SALT, "")!!)
        val ok = MessageDigest.isEqual(hash(pin, salt), decode(stored))
        if (ok) {
            resetFailures(c)
            return PinResult(true, 0, MAX_ATTEMPTS)
        }

        val fails = p.getInt(KEY_FAILS, 0) + 1
        return if (fails >= MAX_ATTEMPTS) {
            p.edit()
                .putInt(KEY_FAILS, 0)
                .putLong(KEY_LOCKOUT_UNTIL, System.currentTimeMillis() + LOCKOUT_MS)
                .apply()
            PinResult(false, LOCKOUT_MS, 0)
        } else {
            p.edit().putInt(KEY_FAILS, fails).apply()
            PinResult(false, 0, MAX_ATTEMPTS - fails)
        }
    }

    fun resetFailures(c: Context) {
        prefs(c).edit().putInt(KEY_FAILS, 0).putLong(KEY_LOCKOUT_UNTIL, 0).apply()
    }

    /** Kalan bekleme süresi (ms). Saat geri alınırsa en fazla LOCKOUT_MS kadar bekletir. */
    fun lockoutRemaining(c: Context): Long {
        val until = prefs(c).getLong(KEY_LOCKOUT_UNTIL, 0)
        val remaining = until - System.currentTimeMillis()
        return remaining.coerceIn(0, LOCKOUT_MS)
    }

    // ---- Kilitli uygulamalar ----

    fun lockedApps(c: Context): Set<String> =
        prefs(c).getStringSet(KEY_APPS, emptySet())?.toSet() ?: emptySet()

    fun setAppLocked(c: Context, pkg: String, locked: Boolean) {
        val apps = lockedApps(c).toMutableSet()
        if (locked) apps.add(pkg) else apps.remove(pkg)
        prefs(c).edit().putStringSet(KEY_APPS, apps).apply()
    }

    // ---- Ayarlar ----

    fun isEnabled(c: Context): Boolean = prefs(c).getBoolean(KEY_ENABLED, true)

    fun setEnabled(c: Context, value: Boolean) {
        prefs(c).edit().putBoolean(KEY_ENABLED, value).apply()
    }

    fun isBiometricEnabled(c: Context): Boolean = prefs(c).getBoolean(KEY_BIOMETRIC, false)

    fun setBiometricEnabled(c: Context, value: Boolean) {
        prefs(c).edit().putBoolean(KEY_BIOMETRIC, value).apply()
    }

    // ---- Yardımcılar ----

    private fun hash(pin: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(pin.toCharArray(), salt, ITERATIONS, 256)
        return try {
            SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
    }

    private fun encode(b: ByteArray) = Base64.encodeToString(b, Base64.NO_WRAP)
    private fun decode(s: String) = Base64.decode(s, Base64.NO_WRAP)
}

/** Bu oturumda PIN'i girilmiş uygulamalar. Ana ekrana dönünce ya da ekran kapanınca sıfırlanır. */
object LockSession {
    private val unlocked = mutableSetOf<String>()

    @Synchronized fun unlock(pkg: String) { unlocked.add(pkg) }
    @Synchronized fun isUnlocked(pkg: String) = pkg in unlocked
    @Synchronized fun clear() { unlocked.clear() }
}
