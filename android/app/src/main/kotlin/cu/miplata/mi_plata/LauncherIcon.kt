package cu.miplata.mi_plata

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/**
 * El icono del lanzador, del color del tema. Cada color es un alias de la
 * actividad en el manifiesto y solo uno está activo.
 */
object LauncherIcon {
    // El verde se llama como la actividad de antes, para no perder el acceso
    // directo que ya tenían en la pantalla de inicio.
    private const val DEFAULT = "MainActivity"
    private val aliases = mapOf(
        "billete" to DEFAULT,
        "azul" to "IconoAzul",
        "morado" to "IconoMorado",
        "grafito" to "IconoGrafito",
        "tradicion" to "IconoTradicion",
    )

    fun apply(context: Context, palette: String) {
        val wanted = aliases[palette] ?: return
        val manager = context.packageManager
        fun component(name: String) =
            ComponentName(context.packageName, "cu.miplata.mi_plata.$name")
        val active = aliases.values.firstOrNull {
            when (manager.getComponentEnabledSetting(component(it))) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> it == DEFAULT
                else -> false
            }
        }
        if (active == wanted) return
        fun set(name: String, state: Int) = manager.setComponentEnabledSetting(
            component(name),
            state,
            PackageManager.DONT_KILL_APP,
        )
        // Primero el nuevo, para que nunca falte un icono.
        set(wanted, PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
        for (name in aliases.values) {
            if (name != wanted) set(name, PackageManager.COMPONENT_ENABLED_STATE_DISABLED)
        }
    }
}
