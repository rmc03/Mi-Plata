package cu.miplata.mi_plata

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings

/** Un nivel de vibración por tipo de acción (ver lib/util/haptics.dart). */
object Haptics {
    @Suppress("DEPRECATION")
    fun play(context: Context, kind: String) {
        val vibrator = if (Build.VERSION.SDK_INT >= 31) {
            context.getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (!vibrator.hasVibrator()) return

        // Se respeta «Vibración al tocar» de Android. Desde la 13 lo hace el
        // sistema al marcar la vibración como táctil.
        if (Build.VERSION.SDK_INT < 33 &&
            Settings.System.getInt(
                context.contentResolver,
                Settings.System.HAPTIC_FEEDBACK_ENABLED,
                1,
            ) == 0
        ) {
            return
        }

        if (Build.VERSION.SDK_INT < 26) {
            vibrator.vibrate(if (kind == "tap") 10L else 30L)
            return
        }
        val effect = effect(kind)
        if (Build.VERSION.SDK_INT >= 33) {
            vibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH),
            )
        } else {
            vibrator.vibrate(
                effect,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .build(),
            )
        }
    }

    private fun effect(kind: String): VibrationEffect {
        if (Build.VERSION.SDK_INT >= 29) {
            when (kind) {
                "tap" -> return VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
                "select" -> return VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
                "delete" -> return VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
            }
        }
        // Pares de espera y vibración, en milisegundos, con su fuerza (0–255).
        return when (kind) {
            "tap" -> pattern(longArrayOf(0, 10), intArrayOf(0, 50))
            "select" -> pattern(longArrayOf(0, 18), intArrayOf(0, 100))
            "delete" -> pattern(longArrayOf(0, 45), intArrayOf(0, 230))
            "success" -> pattern(longArrayOf(0, 20, 80, 35), intArrayOf(0, 110, 0, 190))
            "warning" -> pattern(longArrayOf(0, 70, 110, 70), intArrayOf(0, 210, 0, 210))
            else -> pattern(longArrayOf(0, 40, 60, 40, 60, 90), intArrayOf(0, 255, 0, 255, 0, 255))
        }
    }

    private fun pattern(timings: LongArray, amplitudes: IntArray): VibrationEffect =
        VibrationEffect.createWaveform(timings, amplitudes, -1)
}
