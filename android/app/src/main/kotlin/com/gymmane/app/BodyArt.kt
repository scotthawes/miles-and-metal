package com.gymmane.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import androidx.core.graphics.PathParser
import org.json.JSONObject
import kotlin.math.ceil
import kotlin.math.min
import kotlin.math.roundToInt

object BodyArt {
    private class Art(
        val base: List<Path>,
        val lite: List<Path>,
        val fills: Map<String, List<Path>>,
    )

    private const val VIEW_W = 535f
    private const val VIEW_H = 462f
    private var cached: Art? = null

    @Synchronized
    private fun load(c: Context): Art? {
        cached?.let { return it }
        return try {
            val raw = c.assets.open("body_paths.json").bufferedReader().use { it.readText() }
            val json = JSONObject(raw)
            fun paths(arr: org.json.JSONArray?): List<Path> {
                if (arr == null) return emptyList()
                return (0 until arr.length()).mapNotNull { i ->
                    PathParser.createPathFromPathData(arr.optString(i))
                }
            }
            val fillsJson = json.optJSONObject("fills")
            val fills = if (fillsJson == null) emptyMap() else {
                val keys = fillsJson.keys()
                val out = LinkedHashMap<String, List<Path>>()
                while (keys.hasNext()) {
                    val k = keys.next()
                    out[k] = paths(fillsJson.optJSONArray(k))
                }
                out
            }
            val art = Art(
                base = paths(json.optJSONArray("base")),
                lite = paths(json.optJSONArray("lite")),
                fills = fills,
            ).also { cached = it }
            art
        } catch (_: Throwable) {
            null
        }
    }

    fun render(c: Context, intensity: Map<String, Double>, p: WidgetPalette): Bitmap? {
        val art = load(c) ?: return null
        val dm = c.resources.displayMetrics
        val w = (306f * dm.density).roundToInt().coerceAtLeast(1)
        val h = (184f * dm.density).roundToInt().coerceAtLeast(1)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val scale = min(w / VIEW_W, h / VIEW_H)
        canvas.save()
        canvas.translate((w - VIEW_W * scale) / 2f, (h - VIEW_H * scale) / 2f)
        canvas.scale(scale, scale)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        art.base.forEach { paint.color = p.bodyBase; canvas.drawPath(it, paint) }
        art.lite.forEach { paint.color = p.bodyLite; canvas.drawPath(it, paint) }
        for ((id, paths) in art.fills) {
            val v = intensity[id] ?: 0.0
            val level = if (v <= 0.05) 0 else min(4, ceil(v * 4).toInt())
            paint.color = if (level == 0) p.muscleIdle else p.heat[level - 1]
            paths.forEach { canvas.drawPath(it, paint) }
        }
        canvas.restore()
        return bitmap
    }
}
