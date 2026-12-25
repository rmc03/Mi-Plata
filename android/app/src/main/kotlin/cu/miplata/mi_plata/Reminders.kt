package cu.miplata.mi_plata

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Programa los avisos que prepara la app (lib/data/reminders.dart) y los muestra
 * a su hora, aunque esté cerrada. Se guardan para volver a programarlos tras
 * reiniciar el teléfono.
 */
object Reminders {
    private const val PREFS = "recordatorios"
    private const val LIST = "lista"

    /** Cada canal tiene su vibración y se ajusta aparte en Android. */
    private val channels = listOf(
        Triple("pagos", "Pagos fijos", longArrayOf(0, 250, 150, 250)),
        Triple("deudas", "Deudas y metas", longArrayOf(0, 450, 200, 150, 120, 150)),
        Triple("habitos", "Anotar gastos y respaldo", longArrayOf(0, 150)),
        Triple("frases", "Frases motivadoras", longArrayOf(0, 100)),
    )

    fun createChannels(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = context.getSystemService(NotificationManager::class.java)
        for ((id, name, vibration) in channels) {
            val importance = if (id == "habitos" || id == "frases") {
                NotificationManager.IMPORTANCE_DEFAULT
            } else {
                NotificationManager.IMPORTANCE_HIGH
            }
            val channel = NotificationChannel(id, name, importance)
            channel.enableVibration(true)
            channel.vibrationPattern = vibration
            manager.createNotificationChannel(channel)
        }
    }

    /** Sustituye todo lo programado por [json]. */
    fun sync(context: Context, json: String) {
        for (old in load(context)) alarms(context).cancel(alarm(context, old.getInt("id")))
        val list = JSONArray(json)
        val next = (0 until list.length()).map { list.getJSONObject(it) }
        save(context, next)
        for (item in next) set(context, item)
    }

    /** Tras reiniciar, actualizar la app o cambiar la hora. */
    fun reschedule(context: Context) {
        val now = System.currentTimeMillis()
        val kept = load(context).filter { item ->
            val every = item.optInt("everyDays")
            while (every > 0 && item.getLong("at") <= now) advance(item, every)
            item.getLong("at") > now
        }
        save(context, kept)
        createChannels(context)
        for (item in kept) set(context, item)
    }

    /** Ha sonado la alarma [id]. */
    fun fire(context: Context, id: Int) {
        val list = load(context).toMutableList()
        val item = list.firstOrNull { it.getInt("id") == id } ?: return
        show(context, item)
        val every = item.optInt("everyDays")
        if (every > 0) {
            do advance(item, every) while (item.getLong("at") <= System.currentTimeMillis())
            set(context, item)
        } else {
            list.remove(item)
        }
        save(context, list)
    }

    fun test(context: Context) {
        createChannels(context)
        show(
            context,
            JSONObject()
                .put("id", 1)
                .put("channel", "pagos")
                .put("title", "Así te avisará Mi Plata")
                .put("body", "Los pagos, las deudas y las metas llegan como este aviso."),
        )
    }

    /** Días de calendario, para que el cambio de horario no corra la hora. */
    private fun advance(item: JSONObject, days: Int) {
        val calendar = Calendar.getInstance()
        calendar.timeInMillis = item.getLong("at")
        calendar.add(Calendar.DAY_OF_MONTH, days)
        item.put("at", calendar.timeInMillis)
    }

    private fun load(context: Context): List<JSONObject> {
        val text = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(LIST, "[]")
        val list = JSONArray(text)
        return (0 until list.length()).map { list.getJSONObject(it) }
    }

    private fun save(context: Context, list: List<JSONObject>) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(LIST, JSONArray(list).toString())
            .apply()
    }

    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)

    private fun alarm(context: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        context,
        id,
        Intent(context, AlarmReceiver::class.java).putExtra("id", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Alarma aproximada: no pide permisos especiales y gasta menos batería. */
    private fun set(context: Context, item: JSONObject) {
        alarms(context).setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            item.getLong("at"),
            alarm(context, item.getInt("id")),
        )
    }

    @Suppress("DEPRECATION")
    private fun show(context: Context, item: JSONObject) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val channel = item.getString("channel")
        // Como tocar el icono: trae la app si ya estaba abierta.
        val open = PendingIntent.getActivity(
            context,
            0,
            // A la actividad y no a un alias: el del icono puede cambiar.
            Intent(context, AppActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, channel)
        } else {
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setVibrate(channels.first { it.first == channel }.third)
        }
        builder
            .setSmallIcon(R.drawable.ic_aviso)
            .setColor(0xFF1F4D38.toInt())
            .setContentTitle(item.getString("title"))
            .setContentText(item.getString("body"))
            .setStyle(Notification.BigTextStyle().bigText(item.getString("body")))
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            // Con la pantalla bloqueada, Android puede ocultar el contenido.
            .setVisibility(Notification.VISIBILITY_PRIVATE)
        manager.notify(item.getInt("id"), builder.build())
    }
}

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Reminders.fire(context, intent.getIntExtra("id", 0))
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Reminders.reschedule(context)
    }
}
