package com.gymmane.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.Locale
import kotlin.math.roundToInt

const val OPEN_EXTRA = "gymmane_open"
const val NATIVE_ACTION_ADD = "com.gymmane.app.NATIVE_NUTRI_ADD"

object NativeWidgets {
    fun s(d: SharedPreferences, k: String): String = d.getString(k, null).orEmpty()
    fun i(d: SharedPreferences, k: String, def: Int = 0): Int = d.getString(k, null)?.toIntOrNull() ?: def

    private fun openIntent(c: Context, request: Int, route: String? = null): PendingIntent {
        val intent = Intent(c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (route != null) intent.putExtra(OPEN_EXTRA, route)
        return PendingIntent.getActivity(
            c, request, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    private fun bindOpen(v: RemoteViews, c: Context, route: String? = null) {
        v.setOnClickPendingIntent(R.id.widget_root, openIntent(c, 42, route))
    }

    fun today(c: Context, d: SharedPreferences): RemoteViews {
        val now = Calendar.getInstance()
        val fresh = d.getString("today_stamp", null) == dayStamp(now)
        val plan = d.getString("today_week", null).orEmpty()
        val symbol = when {
            fresh -> s(d, "w_today_symbol")
            plan.isEmpty() -> ""
            plan.getOrNull(weekdayIndex(now)) == '1' -> "→"
            else -> "☕"
        }
        return RemoteViews(c.packageName, R.layout.widget_today).apply {
            setTextViewText(R.id.today_symbol, symbol)
            setTextViewText(R.id.today_label, s(d, "w_today_label"))
            setTextViewText(R.id.today_streak, if (fresh) s(d, "w_today_streak") else "")
            bindOpen(this, c)
        }
    }

    fun stats(c: Context, d: SharedPreferences): RemoteViews {
        return RemoteViews(c.packageName, R.layout.widget_stats).apply {
            setTextViewText(R.id.stats_title, s(d, "w_stats_title"))
            setTextViewText(R.id.stats_streak, s(d, "w_stats_streak"))
            setTextViewText(R.id.stats_unit, s(d, "w_stats_unit"))
            setTextViewText(R.id.stats_sessions, s(d, "w_stats_sessions"))
            setTextViewText(R.id.stats_sessions_label, s(d, "w_stats_sessions_label"))
            setTextViewText(R.id.stats_goal, s(d, "w_stats_goal"))
            setTextViewText(R.id.stats_goal_label, s(d, "w_stats_goal_label"))
            bindOpen(this, c)
        }
    }

    fun week(c: Context, d: SharedPreferences): RemoteViews {
        val now = Calendar.getInstance()
        val first = d.getString("week_first", null)?.toIntOrNull() ?: 1
        val today = (weekdayIndex(now) - (first - 1) + 7) % 7
        val start = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, -today) }
        val fresh = d.getString("week_start", null) == dayStamp(start)
        val labels = s(d, "w_week_labels").split("|")
        val done = (if (fresh) s(d, "w_week_done") else "").padEnd(7, '0')
        val labelIds = intArrayOf(R.id.week_day_0_label, R.id.week_day_1_label, R.id.week_day_2_label, R.id.week_day_3_label, R.id.week_day_4_label, R.id.week_day_5_label, R.id.week_day_6_label)
        val dotIds = intArrayOf(R.id.week_day_0_dot, R.id.week_day_1_dot, R.id.week_day_2_dot, R.id.week_day_3_dot, R.id.week_day_4_dot, R.id.week_day_5_dot, R.id.week_day_6_dot)
        return RemoteViews(c.packageName, R.layout.widget_week).apply {
            setTextViewText(R.id.week_title, s(d, "w_week_title"))
            setTextViewText(R.id.week_count, if (fresh) s(d, "w_week_count") else "0")
            setTextViewText(R.id.week_goal, s(d, "w_week_goal"))
            setProgressBar(R.id.week_progress, 100, if (fresh) i(d, "w_week_progress", 0).coerceIn(0, 100) else 0, false)
            for (n in 0..6) {
                setTextViewText(labelIds[n], labels.getOrNull(n).orEmpty())
                val dot = when {
                    done.getOrNull(n) == '1' -> R.drawable.widget_dot_done
                    n == today -> R.drawable.widget_dot_today
                    else -> R.drawable.widget_dot_todo
                }
                setImageViewResource(dotIds[n], dot)
            }
            bindOpen(this, c)
        }
    }

    fun heatmap(c: Context, d: SharedPreferences): RemoteViews {
        return RemoteViews(c.packageName, R.layout.widget_heatmap).apply {
            setTextViewText(R.id.heat_title, s(d, "w_heat_title"))
            setTextViewText(R.id.heat_streak, s(d, "w_heat_streak"))
            setTextViewText(R.id.heat_active, s(d, "w_heat_active"))
            setTextViewText(R.id.heat_unit, s(d, "w_heat_unit"))
            setProgressBar(R.id.heat_progress, 100, i(d, "w_heat_progress", 0).coerceIn(0, 100), false)
            setTextViewText(R.id.heat_caption, s(d, "w_heat_caption"))
            bindOpen(this, c)
        }
    }

    fun body(c: Context, d: SharedPreferences): RemoteViews {
        val p = WidgetStyle.resolve(c, d)
        val intensity = s(d, "w_body_intensity").split(',').mapNotNull { entry ->
            val parts = entry.split(':')
            if (parts.size != 2) return@mapNotNull null
            val v = parts[1].trim().toDoubleOrNull() ?: return@mapNotNull null
            parts[0].trim() to v
        }.toMap()
        return RemoteViews(c.packageName, R.layout.widget_body).apply {
            setInt(R.id.widget_root, "setBackgroundResource", p.card)
            setTextViewText(R.id.body_title, s(d, "w_body_title"))
            setTextViewText(R.id.body_count, s(d, "w_body_count"))
            setTextColor(R.id.body_title, p.muted)
            setTextColor(R.id.body_count, p.muted)
            BodyArt.render(c, intensity, p)?.let { setImageViewBitmap(R.id.body_map, it) }
            setOnClickPendingIntent(R.id.widget_root, openIntent(c, 204, "progress"))
        }
    }

    fun kcal(c: Context, d: SharedPreferences): RemoteViews {
        val fresh = d.getString("nutri_day", null) == dayStamp(Calendar.getInstance())
        val msg = s(d, "w_kcal_msg")
        fun macro(prefix: String): String {
            if (fresh) return s(d, "w_kcal_${prefix}_value")
            val goal = s(d, "w_kcal_${prefix}_goal")
            return if (goal.isEmpty()) "" else "0/$goal g"
        }
        fun bar(prefix: String): Int = if (fresh) i(d, "w_kcal_${prefix}_bar", 0).coerceIn(0, 100) else 0
        return RemoteViews(c.packageName, R.layout.widget_kcal).apply {
            setTextViewText(R.id.kcal_title, s(d, "w_kcal_title"))
            setTextViewText(R.id.kcal_value, if (fresh) s(d, "w_kcal_value") else "0")
            setTextViewText(R.id.kcal_goal, s(d, "w_kcal_goal"))
            setProgressBar(R.id.kcal_progress, 100, if (fresh) i(d, "w_kcal_progress", 0).coerceIn(0, 100) else 0, false)
            setTextViewText(R.id.kcal_p_label, s(d, "w_kcal_p_label"))
            setTextViewText(R.id.kcal_p_value, macro("p"))
            setProgressBar(R.id.kcal_p_bar, 100, bar("p"), false)
            setTextViewText(R.id.kcal_c_label, s(d, "w_kcal_c_label"))
            setTextViewText(R.id.kcal_c_value, macro("c"))
            setProgressBar(R.id.kcal_c_bar, 100, bar("c"), false)
            setTextViewText(R.id.kcal_f_label, s(d, "w_kcal_f_label"))
            setTextViewText(R.id.kcal_f_value, macro("f"))
            setProgressBar(R.id.kcal_f_bar, 100, bar("f"), false)
            if (msg.isBlank()) setViewVisibility(R.id.kcal_msg, View.GONE) else {
                setViewVisibility(R.id.kcal_msg, View.VISIBLE)
                setTextViewText(R.id.kcal_msg, msg)
            }
            bindOpen(this, c)
        }
    }

    private const val PREFIX_PENDING = "nutri_pending"

    fun current(d: SharedPreferences, prefix: String): Int {
        val today = dayStamp(Calendar.getInstance())
        val saved = if (d.getString("nutri_day", null) == today) d.getString("${prefix}_value", null)?.toIntOrNull() ?: 0 else 0
        val step = d.getString("${prefix}_step", null)?.toIntOrNull() ?: 0
        val kind = if (prefix == "water") "w" else "s"
        var extra = 0
        for (item in d.getString(PREFIX_PENDING, null).orEmpty().split(';')) {
            val p = item.split(',')
            if (p.size != 3 || p[0] != kind) continue
            val ms = p[1].toLongOrNull() ?: continue
            if (dayStamp(Calendar.getInstance().apply { timeInMillis = ms }) != today) continue
            extra += if (kind == "w") p[2].toIntOrNull() ?: 0 else step
        }
        return saved + extra
    }

    private fun label(d: SharedPreferences, prefix: String, value: Int): String = when (d.getString("${prefix}_mode", null) ?: "g") {
        "L" -> {
            val tenths = (value / 100.0).roundToInt()
            if (tenths % 10 == 0) "${tenths / 10}" else String.format(Locale.ROOT, "%.1f", tenths / 10.0).replace(".", d.getString("nutri_dec", null) ?: ".")
        }
        "oz" -> "${(value / 29.5735).roundToInt()}"
        else -> "$value"
    }

    fun nutri(c: Context, d: SharedPreferences, prefix: String): RemoteViews {
        val on = d.getString("nutri_on", "0") == "1"
        val goal = d.getString("${prefix}_goal", null)?.toIntOrNull() ?: 0
        val step = d.getString("${prefix}_step", null)?.toIntOrNull() ?: 0
        val msg = s(d, "nutri_msg")
        val open = openIntent(c, prefix.hashCode(), "nutrition")
        return RemoteViews(c.packageName, R.layout.widget_vessel).apply {
            setTextViewText(R.id.nutri_title, s(d, "${prefix}_title"))
            setOnClickPendingIntent(R.id.widget_root, open)
            if (!on) {
                setTextViewText(R.id.nutri_value, "—")
                setTextViewText(R.id.nutri_goal, "")
                setProgressBar(R.id.nutri_progress, 100, 0, false)
                setViewVisibility(R.id.nutri_pill, View.GONE)
                setViewVisibility(R.id.nutri_message, View.VISIBLE)
                setTextViewText(R.id.nutri_message, msg)
                return@apply
            }
            val value = current(d, prefix)
            setTextViewText(R.id.nutri_value, label(d, prefix, value))
            setTextViewText(R.id.nutri_goal, s(d, "${prefix}_goal_display").let { if (it.isNotEmpty() && !it.startsWith("/")) "/ $it" else it })
            val pct = if (goal <= 0) 0 else (value.toFloat() / goal * 100).roundToInt().coerceIn(0, 100)
            setProgressBar(R.id.nutri_progress, 100, pct, false)
            setViewVisibility(R.id.nutri_message, View.GONE)
            val pill = s(d, "${prefix}_pill")
            setTextViewText(R.id.nutri_pill, pill)
            setViewVisibility(R.id.nutri_pill, if (pill.isBlank()) View.GONE else View.VISIBLE)
            if (step > 0) {
                val add = PendingIntent.getBroadcast(
                    c, prefix.hashCode() + 1,
                    Intent(c, if (prefix == "water") WaterWidgetProvider::class.java else ProteinWidgetProvider::class.java).setAction(NutriBase.ACTION_ADD),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                )
                setOnClickPendingIntent(R.id.nutri_pill, add)
            } else setOnClickPendingIntent(R.id.nutri_pill, open)
        }
    }
}

abstract class NutriBase(private val prefix: String) : DayWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_ADD) {
            val d = es.antonborri.home_widget.HomeWidgetPlugin.getData(context)
            val step = d.getString("${prefix}_step", null)?.toIntOrNull() ?: 0
            if (d.getString("nutri_on", "0") == "1" && step > 0) {
                val entry = if (prefix == "water") "w,${System.currentTimeMillis()},$step" else "s,${System.currentTimeMillis()},${d.getString("${prefix}_food", null).orEmpty()}"
                val pending = d.getString("nutri_pending", null).orEmpty()
                d.edit().putString("nutri_pending", if (pending.isEmpty()) entry else "$pending;$entry").commit()
                val m = AppWidgetManager.getInstance(context)
                val ids = m.getAppWidgetIds(ComponentName(context, javaClass))
                for (id in ids) m.updateAppWidget(id, NativeWidgets.nutri(context, d, prefix))
            }
            return
        }
        super.onReceive(context, intent)
    }
    companion object { const val ACTION_ADD = NATIVE_ACTION_ADD }
}

class TodayWidgetProvider : DayWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.today(c, d))
        scheduleNewDay(c)
    }
}

class WeekWidgetProvider : DayWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.week(c, d))
        scheduleNewDay(c)
    }
}

class HeatmapWidgetProvider : es.antonborri.home_widget.HomeWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.heatmap(c, d))
    }
}

class StatsWidgetProvider : es.antonborri.home_widget.HomeWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.stats(c, d))
    }
}

class BodyWidgetProvider : es.antonborri.home_widget.HomeWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.body(c, d))
    }
}

class KcalWidgetProvider : DayWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.kcal(c, d))
        scheduleNewDay(c)
    }
}

class WaterWidgetProvider : NutriBase("water") {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.nutri(c, d, "water"))
        scheduleNewDay(c)
    }
}

class ProteinWidgetProvider : NutriBase("protein") {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, NativeWidgets.nutri(c, d, "protein"))
        scheduleNewDay(c)
    }
}
