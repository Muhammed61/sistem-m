package com.sistemm.sistem_m

import android.app.admin.DeviceAdminReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent

/**
 * Cihaz yöneticisi. Hiçbir yetki kullanmaz; tek amacı, açıkken Android'in
 * Sistem M'yi kaldırmaya izin vermemesidir. Kaldırmak için önce bu iznin
 * Ayarlar'dan kapatılması gerekir (Ayarlar kilitliyse PIN sorulur).
 */
class AdminReceiver : DeviceAdminReceiver() {

    override fun onDisableRequested(context: Context, intent: Intent): CharSequence =
        context.getString(R.string.admin_disable_warning)

    companion object {
        fun component(context: Context) = ComponentName(context, AdminReceiver::class.java)
    }
}
