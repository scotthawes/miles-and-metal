package com.gymmane.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

object MinimalWidgets {
    private fun s(d: SharedPreferences, k: String): String = d.getString(k, null).orEmpty()

    private fun openIntent(c: Context, request: Int, route: String): PendingIntent {
        val intent = Intent(c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(OPEN_EXTRA, route)
        return PendingIntent.getActivity(
            c, request, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    private fun paintCard(v: RemoteViews, p: WidgetPalette, titleId: Int, titleColor: Int = p.muted) {
        v.setInt(R.id.widget_root, "setBackgroundResource", p.card)
        v.setTextColor(titleId, titleColor)
    }

    fun runToday(c: Context, d: SharedPreferences): RemoteViews {
        val p = WidgetStyle.resolve(c, d)
        val v = RemoteViews(c.packageName, R.layout.widget_run_today)
        v.setInt(R.id.widget_root, "setBackgroundResource", p.card)
        v.setTextColor(R.id.run_title, p.muted)
        v.setTextColor(R.id.run_distance, p.text)
        v.setTextColor(R.id.run_unit, p.muted)
        v.setTextColor(R.id.run_time, p.text)
        v.setTextColor(R.id.run_pace, p.muted)
        val done = s(d, "w_run_state") == "done"
        v.setTextViewText(R.id.run_title, s(d, "w_run_title"))
        if (done) {
            v.setTextViewText(R.id.run_distance, s(d, "w_run_distance"))
            v.setTextViewText(R.id.run_unit, s(d, "w_run_unit"))
            v.setTextViewText(R.id.run_time, s(d, "w_run_time"))
            v.setTextViewText(R.id.run_pace, s(d, "w_run_pace"))
            v.setTextViewTextSize(R.id.run_distance, TypedValue.COMPLEX_UNIT_SP, 38f)
            val splits = s(d, "w_run_splits").split(',').mapNotNull { it.trim().toIntOrNull() }
            val chart = WidgetCharts.splitBars(c, splits, p)
            if (chart != null) {
                v.setImageViewBitmap(R.id.run_chart, chart)
                v.setViewVisibility(R.id.run_chart, View.VISIBLE)
            } else {
                v.setViewVisibility(R.id.run_chart, View.GONE)
            }
            v.setOnClickPendingIntent(R.id.widget_root, openIntent(c, 201, "runs"))
        } else {
            v.setTextViewText(R.id.run_distance, s(d, "w_run_rest"))
            v.setViewVisibility(R.id.run_unit, View.GONE)
            v.setViewVisibility(R.id.run_chart, View.GONE)
            v.setViewVisibility(R.id.run_time, View.GONE)
            v.setTextViewText(R.id.run_pace, s(d, "w_run_action"))
            v.setTextColor(R.id.run_pace, p.accent)
            v.setOnClickPendingIntent(R.id.widget_root, openIntent(c, 201, "run"))
        }
        return v
    }

    fun weekRun(c: Context, d: SharedPreferences): RemoteViews {
        val p = WidgetStyle.resolve(c, d)
        val v = RemoteViews(c.packageName, R.layout.widget_week_run)
        paintCard(v, p, R.id.week_run_title)
        v.setTextColor(R.id.week_run_runs, p.muted)
        v.setTextColor(R.id.week_run_km, p.text)
        v.setTextColor(R.id.week_run_unit, p.muted)
        v.setTextViewText(R.id.week_run_title, s(d, "w_weekrun_title"))
        v.setTextViewText(R.id.week_run_runs, "${s(d, "w_weekrun_runs")} ${s(d, "w_weekrun_runs_label")}".trim())
        v.setTextViewText(R.id.week_run_km, s(d, "w_weekrun_km"))
        v.setTextViewText(R.id.week_run_unit, s(d, "w_weekrun_unit"))
        val values = s(d, "w_weekrun_bars").split(',').mapNotNull { it.trim().toDoubleOrNull() }
        val today = s(d, "w_weekrun_today").toIntOrNull() ?: -1
        if (values.isNotEmpty()) {
            v.setImageViewBitmap(R.id.week_run_bars, WidgetCharts.weekBars(c, values, today, p))
        }
        v.setOnClickPendingIntent(R.id.widget_root, openIntent(c, 202, "runs"))
        return v
    }

    fun refreshAll(c: Context) {
        val manager = AppWidgetManager.getInstance(c) ?: return
        val d = HomeWidgetPlugin.getData(c)
        fun push(cls: Class<out AppWidgetProvider>, build: (Context, SharedPreferences) -> RemoteViews) {
            val ids = manager.getAppWidgetIds(ComponentName(c, cls))
            if (ids.isEmpty()) return
            for (id in ids) manager.updateAppWidget(id, build(c, d))
        }
        push(RunTodayWidgetProvider::class.java) { ctx, prefs -> runToday(ctx, prefs) }
        push(WeekRunWidgetProvider::class.java) { ctx, prefs -> weekRun(ctx, prefs) }
        push(NextWorkoutWidgetProvider::class.java) { ctx, prefs -> nextWorkout(ctx, prefs) }
        push(BodyWidgetProvider::class.java) { ctx, prefs -> NativeWidgets.body(ctx, prefs) }
    }

    fun nextWorkout(c: Context, d: SharedPreferences): RemoteViews {
        val p = WidgetStyle.resolve(c, d)
        val v = RemoteViews(c.packageName, R.layout.widget_next_workout)
        paintCard(v, p, R.id.next_title)
        v.setTextColor(R.id.next_name, p.text)
        v.setTextColor(R.id.next_when, p.accent)
        v.setTextViewText(R.id.next_title, s(d, "w_next_title"))
        v.setTextViewText(R.id.next_name, s(d, "w_next_name"))
        val whenText = s(d, "w_next_when")
        v.setTextViewText(R.id.next_when, whenText)
        v.setViewVisibility(R.id.next_when, if (whenText.isBlank()) View.GONE else View.VISIBLE)
        v.setOnClickPendingIntent(R.id.widget_root, openIntent(c, 203, "routines"))
        return v
    }
}

class RunTodayWidgetProvider : DayWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, MinimalWidgets.runToday(c, d))
        scheduleNewDay(c)
    }
}

class WeekRunWidgetProvider : DayWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, MinimalWidgets.weekRun(c, d))
        scheduleNewDay(c)
    }
}

class NextWorkoutWidgetProvider : DayWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray, d: SharedPreferences) {
        for (id in ids) m.updateAppWidget(id, MinimalWidgets.nextWorkout(c, d))
        scheduleNewDay(c)
    }
}
