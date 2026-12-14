package com.sistemm.sistem_m

import android.animation.ObjectAnimator
import android.content.Intent
import android.os.Bundle
import android.os.CountDownTimer
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.View
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.OnBackPressedCallback
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity

/**
 * Kilitli bir uygulamanın önüne gelen PIN ekranı.
 * Anında açılması için Flutter yerine doğrudan Android ile çizilir.
 */
class LockActivity : FragmentActivity() {

    companion object {
        const val EXTRA_PACKAGE = "package"
    }

    private var targetPackage: String = ""
    private val input = StringBuilder()
    private var pinLength = 4
    private var busy = false
    private var lockoutTimer: CountDownTimer? = null

    private lateinit var appIcon: ImageView
    private lateinit var appName: TextView
    private lateinit var message: TextView
    private lateinit var dots: LinearLayout
    private lateinit var keypad: LinearLayout
    private var biometricKey: View? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_lock)

        appIcon = findViewById(R.id.app_icon)
        appName = findViewById(R.id.app_name)
        message = findViewById(R.id.message)
        dots = findViewById(R.id.dots)
        keypad = findViewById(R.id.keypad)

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() = goHome()
        })

        buildKeypad()
        bind(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        bind(intent)
    }

    /** Kullanıcı kilit ekranındayken ana ekran tuşuna basarsa ekranı kapat. */
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        finish()
    }

    override fun onDestroy() {
        lockoutTimer?.cancel()
        super.onDestroy()
    }

    private fun bind(intent: Intent) {
        targetPackage = intent.getStringExtra(EXTRA_PACKAGE) ?: run { finish(); return }
        if (LockSession.isUnlocked(targetPackage)) { finish(); return }

        pinLength = LockStore.pinLength(this)
        input.clear()
        busy = false

        try {
            val info = packageManager.getApplicationInfo(targetPackage, 0)
            appName.text = packageManager.getApplicationLabel(info)
            appIcon.setImageDrawable(packageManager.getApplicationIcon(info))
        } catch (_: Exception) {
            appName.text = getString(R.string.app_name)
            appIcon.setImageResource(R.drawable.ic_lock)
        }

        buildDots()
        showMessage(getString(R.string.lock_enter_pin), error = false)

        val canUseBiometric = LockStore.isBiometricEnabled(this) && biometricAvailable()
        biometricKey?.visibility = if (canUseBiometric) View.VISIBLE else View.INVISIBLE

        val wait = LockStore.lockoutRemaining(this)
        if (wait > 0) startLockout(wait)
        else if (canUseBiometric) showBiometricPrompt()
    }

    // ---------------- PIN girişi ----------------

    private fun onDigit(d: Char) {
        if (busy || input.length >= pinLength) return
        input.append(d)
        updateDots()
        if (input.length == pinLength) checkPin()
    }

    private fun onDelete() {
        if (busy || input.isEmpty()) return
        input.deleteCharAt(input.length - 1)
        updateDots()
    }

    private fun checkPin() {
        busy = true
        val pin = input.toString()
        Thread {
            val result = LockStore.verifyPin(applicationContext, pin)
            runOnUiThread {
                if (isFinishing) return@runOnUiThread
                busy = false
                when {
                    result.ok -> unlockAndClose()
                    result.lockoutMs > 0 -> { wrongPinFeedback(); startLockout(result.lockoutMs) }
                    else -> {
                        wrongPinFeedback()
                        showMessage(getString(R.string.lock_wrong_pin, result.attemptsLeft), error = true)
                    }
                }
            }
        }.start()
    }

    private fun wrongPinFeedback() {
        input.clear()
        updateDots()
        dots.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
        ObjectAnimator.ofFloat(dots, "translationX", 0f, 24f, -24f, 16f, -16f, 8f, -8f, 0f)
            .setDuration(400)
            .start()
    }

    private fun startLockout(ms: Long) {
        busy = true
        lockoutTimer?.cancel()
        lockoutTimer = object : CountDownTimer(ms, 1000) {
            override fun onTick(left: Long) {
                showMessage(getString(R.string.lock_lockout, (left / 1000) + 1), error = true)
            }
            override fun onFinish() {
                busy = false
                showMessage(getString(R.string.lock_enter_pin), error = false)
            }
        }.start()
    }

    private fun unlockAndClose() {
        LockSession.unlock(targetPackage)
        finish()
        overridePendingTransition(0, 0)
    }

    private fun goHome() {
        startActivity(
            Intent(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_HOME)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        finish()
    }

    // ---------------- Parmak izi ----------------

    private fun biometricAvailable(): Boolean =
        BiometricManager.from(this).canAuthenticate(BIOMETRIC_WEAK) == BiometricManager.BIOMETRIC_SUCCESS

    private fun showBiometricPrompt() {
        if (LockStore.lockoutRemaining(this) > 0) return
        val prompt = BiometricPrompt(
            this,
            ContextCompat.getMainExecutor(this),
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    LockStore.resetFailures(applicationContext)
                    unlockAndClose()
                }
            }
        )
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(getString(R.string.lock_biometric_title, appName.text))
            .setSubtitle(getString(R.string.lock_biometric_subtitle))
            .setNegativeButtonText(getString(R.string.lock_use_pin))
            .setAllowedAuthenticators(BIOMETRIC_WEAK)
            .build()
        prompt.authenticate(info)
    }

    // ---------------- Görünüm ----------------

    private fun showMessage(text: String, error: Boolean) {
        message.text = text
        message.setTextColor(ContextCompat.getColor(this, if (error) R.color.lock_error else R.color.lock_text_dim))
    }

    private fun buildDots() {
        dots.removeAllViews()
        val size = dp(14)
        repeat(pinLength) {
            dots.addView(View(this).apply {
                layoutParams = LinearLayout.LayoutParams(size, size).apply {
                    marginStart = dp(9); marginEnd = dp(9)
                }
                setBackgroundResource(R.drawable.dot_empty)
            })
        }
    }

    private fun updateDots() {
        for (i in 0 until dots.childCount) {
            dots.getChildAt(i).setBackgroundResource(
                if (i < input.length) R.drawable.dot_filled else R.drawable.dot_empty
            )
        }
    }

    private fun buildKeypad() {
        val rows = listOf(
            listOf("1", "2", "3"),
            listOf("4", "5", "6"),
            listOf("7", "8", "9"),
            listOf("bio", "0", "del"),
        )
        for (row in rows) {
            val line = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            for (key in row) line.addView(makeKey(key))
            keypad.addView(line)
        }
    }

    private fun makeKey(key: String): View {
        val size = dp(76)
        val params = LinearLayout.LayoutParams(size, size).apply {
            setMargins(dp(12), dp(7), dp(12), dp(7))
        }
        val view: View = when (key) {
            "del", "bio" -> ImageView(this).apply {
                setImageResource(if (key == "del") R.drawable.ic_backspace else R.drawable.ic_fingerprint)
                scaleType = ImageView.ScaleType.CENTER
                setBackgroundResource(R.drawable.bg_key_plain)
                contentDescription = getString(if (key == "del") R.string.lock_delete else R.string.lock_fingerprint)
                setOnClickListener { if (key == "del") onDelete() else showBiometricPrompt() }
                if (key == "del") setOnLongClickListener {
                    if (!busy) { input.clear(); updateDots() }
                    true
                }
                if (key == "bio") { biometricKey = this; visibility = View.INVISIBLE }
            }
            else -> TextView(this).apply {
                text = key
                textSize = 28f
                gravity = Gravity.CENTER
                setTextColor(ContextCompat.getColor(this@LockActivity, R.color.lock_text))
                setBackgroundResource(R.drawable.bg_key)
                setOnClickListener {
                    it.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                    onDigit(key[0])
                }
            }
        }
        view.layoutParams = params
        return view
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()
}
