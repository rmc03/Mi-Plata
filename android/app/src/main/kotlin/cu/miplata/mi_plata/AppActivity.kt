package cu.miplata.mi_plata

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class AppActivity : FlutterActivity() {
    /** Quien espera la respuesta al diálogo de permiso. */
    private var pending: MethodChannel.Result? = null

    /** El color del icono que pide la app; se cambia al salir de ella. */
    private var icon: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Reminders.createChannels(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mi_plata/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "icon" -> {
                        icon = call.arguments as String
                        result.success(null)
                    }
                    "vibrate" -> {
                        Haptics.play(this, call.arguments as String)
                        result.success(null)
                    }
                    "schedule" -> {
                        Reminders.sync(this, call.arguments as String)
                        result.success(null)
                    }
                    "ratesSchedule" -> {
                        val urls = (call.arguments as? List<*>)?.filterIsInstance<String>()
                        RatesJob.schedule(this, urls)
                        result.success(null)
                    }
                    "ratesCached" -> result.success(RatesJob.cached(this))
                    "allowed" -> result.success(allowed())
                    "request" -> request(call.arguments as Boolean, result)
                    "settings" -> {
                        openSettings()
                        result.success(null)
                    }
                    "test" -> {
                        Reminders.test(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Cambiar el icono con la app delante la cerraría en algunos teléfonos.
    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) icon?.let { LauncherIcon.apply(this, it) }
    }

    private fun allowed(): Boolean =
        getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    /** Antes de Android 13 no hay diálogo: el permiso viene concedido. */
    private fun request(once: Boolean, result: MethodChannel.Result) {
        val permission = Manifest.permission.POST_NOTIFICATIONS
        val prefs = getSharedPreferences("permisos", MODE_PRIVATE)
        val asked = prefs.getBoolean("notificaciones", false)
        val granted = Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
        if (granted || (once && asked) || pending != null) {
            result.success(allowed())
            return
        }
        prefs.edit().putBoolean("notificaciones", true).apply()
        pending = result
        requestPermissions(arrayOf(permission), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        pending?.success(allowed())
        pending = null
    }

    private fun openSettings() {
        val intent = if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            )
        }
        startActivity(intent)
    }

    private companion object {
        const val PERMISSION_REQUEST = 41
    }
}
