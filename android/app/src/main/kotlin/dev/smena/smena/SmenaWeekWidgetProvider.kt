package dev.smena.smena

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

class SmenaWeekWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            SmenaWidgetStore.removeWeekOffset(context, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action != ACTION_WEEK_PREV && action != ACTION_WEEK_NEXT && action != ACTION_WEEK_RESET) {
            return
        }
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return

        val current = SmenaWidgetStore.getWeekOffset(context, appWidgetId)
        val next = when (action) {
            ACTION_WEEK_PREV -> current - 1
            ACTION_WEEK_NEXT -> current + 1
            ACTION_WEEK_RESET -> 0
            else -> current
        }
        SmenaWidgetStore.setWeekOffset(context, appWidgetId, next)
        updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
    }

    companion object {
        const val ACTION_WEEK_PREV = "dev.smena.app.widget.ACTION_WEEK_PREV"
        const val ACTION_WEEK_NEXT = "dev.smena.app.widget.ACTION_WEEK_NEXT"
        const val ACTION_WEEK_RESET = "dev.smena.app.widget.ACTION_WEEK_RESET"
        private const val MAX_PILLS_PER_DAY = 4

        private val WEEKEND_IDS = intArrayOf(
            R.id.week_weekend_0,
            R.id.week_weekend_1,
            R.id.week_weekend_2,
            R.id.week_weekend_3,
            R.id.week_weekend_4,
            R.id.week_weekend_5,
            R.id.week_weekend_6,
        )
        private val TODAY_IDS = intArrayOf(
            R.id.week_today_0,
            R.id.week_today_1,
            R.id.week_today_2,
            R.id.week_today_3,
            R.id.week_today_4,
            R.id.week_today_5,
            R.id.week_today_6,
        )
        private val DAY_IDS = intArrayOf(
            R.id.week_day_0,
            R.id.week_day_1,
            R.id.week_day_2,
            R.id.week_day_3,
            R.id.week_day_4,
            R.id.week_day_5,
            R.id.week_day_6,
        )
        private val PILLS_IDS = intArrayOf(
            R.id.week_pills_0,
            R.id.week_pills_1,
            R.id.week_pills_2,
            R.id.week_pills_3,
            R.id.week_pills_4,
            R.id.week_pills_5,
            R.id.week_pills_6,
        )

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val payload = SmenaWidgetStore.loadPayload(context)
            val weekOffset = SmenaWidgetStore.getWeekOffset(context, appWidgetId)
            val today = SmenaWidgetStore.todayCalendar()
            val todayKey = SmenaWidgetStore.dateKey(today)
            val start = SmenaWidgetStore.startOfWeek(today, payload.firstDayOfWeek, weekOffset)

            val views = RemoteViews(context.packageName, R.layout.widget_week)

            val cardAlpha = SmenaWidgetStore.cardAlpha(payload.backgroundOpacity)
            val wkndAlpha = SmenaWidgetStore.weekendAlpha(payload.backgroundOpacity)
            views.setInt(R.id.widget_week_card_bg, "setImageAlpha", cardAlpha)

            // Tap anywhere on card opens app
            views.setOnClickPendingIntent(
                R.id.widget_week_root,
                SmenaWidgetStore.launchAppPendingIntent(context, appWidgetId * 10),
            )

            // Navigation controls
            views.setOnClickPendingIntent(
                R.id.week_next_btn,
                SmenaWidgetStore.actionPendingIntent(
                    context,
                    SmenaWeekWidgetProvider::class.java,
                    ACTION_WEEK_NEXT,
                    appWidgetId,
                    appWidgetId * 10 + 1,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.week_prev_btn,
                SmenaWidgetStore.actionPendingIntent(
                    context,
                    SmenaWeekWidgetProvider::class.java,
                    ACTION_WEEK_PREV,
                    appWidgetId,
                    appWidgetId * 10 + 2,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.week_today_reset,
                SmenaWidgetStore.actionPendingIntent(
                    context,
                    SmenaWeekWidgetProvider::class.java,
                    ACTION_WEEK_RESET,
                    appWidgetId,
                    appWidgetId * 10 + 3,
                ),
            )

            val showBackAndReset = weekOffset != 0
            views.setViewVisibility(
                R.id.week_prev_btn,
                if (showBackAndReset) View.VISIBLE else View.GONE,
            )
            views.setViewVisibility(
                R.id.week_today_reset,
                if (showBackAndReset) View.VISIBLE else View.GONE,
            )
            views.setTextViewText(
                R.id.week_today_reset,
                if (payload.localeCode == "en") "Today" else "Сегодня",
            )

            val cursor = SmenaWidgetStore.cloneDateOnly(start)
            val todayTextColor = Color.parseColor("#111111")
            for (i in 0 until 7) {
                val key = SmenaWidgetStore.dateKey(cursor)
                val dayNum = cursor.get(Calendar.DAY_OF_MONTH).toString()
                val isToday = key == todayKey
                val isWeekend = SmenaWidgetStore.isWeekend(cursor)

                // Weekend vertical column strip
                if (isWeekend) {
                    views.setViewVisibility(WEEKEND_IDS[i], View.VISIBLE)
                    views.setInt(WEEKEND_IDS[i], "setImageAlpha", wkndAlpha)
                } else {
                    views.setViewVisibility(WEEKEND_IDS[i], View.INVISIBLE)
                }

                // Day number + Today white capsule pill
                views.setTextViewText(DAY_IDS[i], dayNum)
                views.setViewVisibility(TODAY_IDS[i], if (isToday) View.VISIBLE else View.INVISIBLE)
                views.setTextColor(DAY_IDS[i], if (isToday) todayTextColor else Color.WHITE)

                // Shift pills (up to 4 stacked full-column-width rounded pills)
                views.removeAllViews(PILLS_IDS[i])
                val items = payload.days[key].orEmpty()
                val count = items.size.coerceAtMost(MAX_PILLS_PER_DAY)
                for (p in 0 until count) {
                    val item = items[p]
                    val pill = RemoteViews(context.packageName, R.layout.widget_pill_item)
                    val fillColor = SmenaWidgetStore.opaqueColor(item.color)
                    pill.setInt(R.id.pill_bg, "setColorFilter", fillColor)
                    pill.setInt(R.id.pill_bg, "setImageAlpha", SmenaWidgetStore.pillAlpha(item.color))
                    pill.setTextViewText(R.id.pill_text, item.label)
                    pill.setTextColor(R.id.pill_text, SmenaWidgetStore.contrastTextColor(fillColor))
                    views.addView(PILLS_IDS[i], pill)
                }

                cursor.add(Calendar.DAY_OF_MONTH, 1)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
