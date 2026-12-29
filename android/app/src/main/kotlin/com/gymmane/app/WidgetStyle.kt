package com.gymmane.app

import android.app.UiModeManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.content.res.Resources

data class WidgetPalette(
    val card: Int,
    val text: Int,
    val muted: Int,
    val accent: Int,
    val track: Int,
    val bodyBase: Int,
    val bodyLite: Int,
    val muscleIdle: Int,
    val heat: IntArray,
)

object WidgetStyle {
    fun isNight(c: Context): Boolean {
        val ui = c.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
        when (ui?.nightMode) {
            UiModeManager.MODE_NIGHT_YES -> return true
            UiModeManager.MODE_NIGHT_NO -> return false
        }
        val mode = Resources.getSystem().configuration.uiMode
        return (mode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    }

    fun resolve(c: Context, d: SharedPreferences): WidgetPalette {
        return when (d.getString("widget_scheme", "system") ?: "system") {
            "light" -> light()
            "dark" -> dark()
            "transparent" -> if (isNight(c)) glassDark() else glassLight()
            else -> if (isNight(c)) dark() else light()
        }
    }

    private fun dark() = WidgetPalette(
        card = R.drawable.widget_card_dark,
        text = 0xFFFFFFFF.toInt(),
        muted = 0xFF9A9A9A.toInt(),
        accent = 0xFFD9A184.toInt(),
        track = 0xFF2A2A2A.toInt(),
        bodyBase = 0xFF2B2B2B.toInt(),
        bodyLite = 0xFF353535.toInt(),
        muscleIdle = 0xFF4E4E4E.toInt(),
        heat = intArrayOf(0xFF7A4028.toInt(), 0xFFB4632C.toInt(), 0xFFE38B3A.toInt(), 0xFFFFC168.toInt()),
    )

    private fun light() = WidgetPalette(
        card = R.drawable.widget_card_light,
        text = 0xFF1A1713.toInt(),
        muted = 0xFF5F574F.toInt(),
        accent = 0xFF9E4E27.toInt(),
        track = 0xFFECE8E3.toInt(),
        bodyBase = 0xFFECE8E3.toInt(),
        bodyLite = 0xFFE1DCD5.toInt(),
        muscleIdle = 0xFFC7C1B9.toInt(),
        heat = intArrayOf(0xFFD9B48A.toInt(), 0xFFC07A3C.toInt(), 0xFF9E4A24.toInt(), 0xFF6E2A16.toInt()),
    )

    private fun glassDark() = WidgetPalette(
        card = R.drawable.widget_card_glass_dark,
        text = 0xFFFFFFFF.toInt(),
        muted = 0xFFBEB6AE.toInt(),
        accent = 0xFFE3AD92.toInt(),
        track = 0x21FFFFFF,
        bodyBase = 0x8F2B2B2B.toInt(),
        bodyLite = 0x7A353535,
        muscleIdle = 0x804E4E4E.toInt(),
        heat = intArrayOf(0xFF7A4028.toInt(), 0xFFB4632C.toInt(), 0xFFE38B3A.toInt(), 0xFFFFC168.toInt()),
    )

    private fun glassLight() = WidgetPalette(
        card = R.drawable.widget_card_glass_light,
        text = 0xFF1A1713.toInt(),
        muted = 0xFF5A5148.toInt(),
        accent = 0xFF9E4E27.toInt(),
        track = 0x1A1A1713,
        bodyBase = 0xA3ECE8E3.toInt(),
        bodyLite = 0x80E1DCD5.toInt(),
        muscleIdle = 0x94C7C1B9.toInt(),
        heat = intArrayOf(0xFFD9B48A.toInt(), 0xFFC07A3C.toInt(), 0xFF9E4A24.toInt(), 0xFF6E2A16.toInt()),
    )
}
