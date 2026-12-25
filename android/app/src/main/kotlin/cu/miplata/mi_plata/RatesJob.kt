package cu.miplata.mi_plata

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.PersistableBundle
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

/**
 * Baja las tasas aunque la app no esté a la vista. Android congela las apps que
 * quedan atrás, así que lo hace su programador de tareas: cuando hay conexión,
 * y si falla lo reintenta cada vez más tarde. La app lee lo guardado al volver
 * (lib/data/rates_sync.dart).
 */
class RatesJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        val url = params.extras.getString(URL_KEY) ?: return false
        thread {
            val ok = runCatching { download(this, url) }.isSuccess
            jobFinished(params, !ok)
        }
        return true
    }

    /** Si Android lo corta (se fue la red), se repite después. */
    override fun onStopJob(params: JobParameters): Boolean = true

    companion object {
        private const val ID = 7301
        private const val URL_KEY = "url"
        private const val FILE = "tasas.json"
        private const val EVERY = 60 * 60 * 1000L
        private const val FIRST_RETRY = 30 * 1000L
        private const val TIMEOUT = 30 * 1000

        /** Con [url] queda programado; sin ella, se cancela. */
        fun schedule(context: Context, url: String?) {
            val scheduler = context.getSystemService(JobScheduler::class.java)
            if (url == null) {
                scheduler.cancel(ID)
                return
            }
            // Programarlo en cada apertura volvería a empezar la cuenta.
            if (scheduler.allPendingJobs.any { it.id == ID }) return
            val job = JobInfo.Builder(ID, ComponentName(context, RatesJob::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPeriodic(EVERY)
                .setBackoffCriteria(FIRST_RETRY, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .setExtras(PersistableBundle().apply { putString(URL_KEY, url) })
                .build()
            scheduler.schedule(job)
        }

        /** Lo último que se bajó, tal como lo dio el servidor. */
        fun cached(context: Context): String? =
            File(context.filesDir, FILE).takeIf { it.exists() }?.readText()

        private fun download(context: Context, url: String) {
            val connection = URL(url).openConnection() as HttpURLConnection
            try {
                connection.connectTimeout = TIMEOUT
                connection.readTimeout = TIMEOUT
                val body = connection.inputStream.bufferedReader().use { it.readText() }
                // Solo se guarda una respuesta con tasas, y entera.
                check(JSONObject(body).getJSONArray("historial").length() > 0)
                val partial = File(context.filesDir, "$FILE.tmp")
                partial.writeText(body)
                check(partial.renameTo(File(context.filesDir, FILE)))
            } finally {
                connection.disconnect()
            }
        }
    }
}
