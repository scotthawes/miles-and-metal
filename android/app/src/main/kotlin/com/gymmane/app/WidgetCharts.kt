package com.gymmane.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

object WidgetCharts {
    private fun alpha(color: Int, fraction: Float): Int {
        val a = (Color.alpha(color) * fraction).roundToInt().coerceIn(0, 255)
        return (color and 0x00FFFFFF) or (a shl 24)
    }

    fun splitBars(c: Context, splits: List<Int>, p: WidgetPalette): Bitmap? {
        if (splits.isEmpty()) return null
        val dm = c.resources.displayMetrics
        val w = (74f * dm.density).roundToInt().coerceAtLeast(1)
        val h = (34f * dm.density).roundToInt().coerceAtLeast(1)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        val n = splits.size.coerceAtMost(7)
        val gap = 3f * dm.density
        val barW = (w - gap * (n - 1)) / n
        if (barW <= 0f) return bitmap
        val lo = splits.take(n).minOrNull() ?: 0
        val hi = splits.take(n).maxOrNull() ?: 0
        val span = max(8, hi - lo).toFloat()
        val radius = min(3f * dm.density, barW / 2f)
        for (i in 0 until n) {
            val v = splits[i]
            val ratio = 0.38f + (hi - v) / span * 0.62f
            val barH = max(2f * dm.density, h * ratio)
            val left = i * (barW + gap)
            paint.color = if (v == lo) p.accent else alpha(p.accent, 0.46f)
            canvas.drawRoundRect(RectF(left, h - barH, left + barW, h.toFloat()), radius, radius, paint)
        }
        return bitmap
    }

    fun weekBars(c: Context, values: List<Double>, today: Int, p: WidgetPalette): Bitmap {
        val dm = c.resources.displayMetrics
        val w = (140f * dm.density).roundToInt().coerceAtLeast(1)
        val h = (40f * dm.density).roundToInt().coerceAtLeast(1)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        val vals = (0 until 7).map { values.getOrElse(it) { 0.0 }.coerceAtLeast(0.0) }
        val maxV = max(vals.maxOrNull() ?: 0.0, 0.001)
        val gap = 3f * dm.density
        val slot = w / 7f
        val barW = max(1f, slot - gap)
        val stub = 3f * dm.density
        val topRadius = min(4f * dm.density, barW / 2f)
        for (i in 0 until 7) {
            val v = vals[i]
            val barH = if (v <= 0.0001) stub else max(8f * dm.density, (h * (v / maxV)).toFloat())
            val left = i * slot + gap / 2f
            val radius = min(topRadius, min(barW / 2f, barH / 2f))
            paint.color = when {
                v <= 0.0001 -> p.track
                i == today -> p.accent
                else -> alpha(p.accent, 0.46f)
            }
            canvas.drawRoundRect(RectF(left, h - barH, left + barW, h.toFloat()), radius, radius, paint)
        }
        return bitmap
    }
}
