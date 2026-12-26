package dev.smena.smena

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

class SmenaSmallWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_SMALL_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val appWidgetId = intent.getIntExtra(
                AppWidgetManager.EXTRA_APPWIDGET_ID,
                AppWidgetManager.INVALID_APPWIDGET_ID,
            )
            if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
                updateWidget(context, manager, appWidgetId)
            }
        }
    }

    companion object {
        const val ACTION_SMALL_REFRESH = "dev.smena.app.widget.ACTION_SMALL_REFRESH"

        private val DAY_IDS = intArrayOf(
            R.id.small_day_0,
            R.id.small_day_1,
            R.id.small_day_2,
            R.id.small_day_3,
        )
        private val PILL_BG_IDS = intArrayOf(
            R.id.small_pill_bg_0,
            R.id.small_pill_bg_1,
            R.id.small_pill_bg_2,
            R.id.small_pill_bg_3,
        )
        private val PILL_TEXT_IDS = intArrayOf(
            R.id.small_pill_text_0,
            R.id.small_pill_text_1,
            R.id.small_pill_text_2,
            R.id.small_pill_text_3,
        )
        private val EXTRA_IDS = intArrayOf(
            R.id.small_extra_0,
            R.id.small_extra_1,
            R.id.small_extra_2,
            R.id.small_extra_3,
        )

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val payload = SmenaWidgetStore.loadPayload(context)
            val today = SmenaWidgetStore.todayCalendar()
            val locale = payload.localeCode

            val views = RemoteViews(context.packageName, R.layout.widget_small)
            views.setInt(
                R.id.widget_small_card_bg,
                "setImageAlpha",
                SmenaWidgetStore.cardAlpha(payload.backgroundOpacity),
            )
            views.setOnClickPendingIntent(
                R.id.widget_small_root,
                SmenaWidgetStore.launchAppPendingIntent(context, 10000 + appWidgetId),
            )

            // Header: white today capsule + weekday, month
            views.setTextViewText(
                R.id.small_today_badge,
                today.get(Calendar.DAY_OF_MONTH).toString(),
            )
            val todayWd = SmenaWidgetStore.shortWeekday(SmenaWidgetStore.isoWeekday(today), locale)
            val todayMonth = SmenaWidgetStore.shortMonth(today.get(Calendar.MONTH), locale)
            views.setTextViewText(R.id.small_today_label, "$todayWd, $todayMonth")

            val cursor = SmenaWidgetStore.cloneDateOnly(today)
            val offLabel = if (locale == "en") "Off" else "Вых."
            val mutedText = Color.parseColor("#80FFFFFF")
            val dayNormalColor = Color.parseColor("#B8FFFFFF")

            for (i in 0 until 4) {
                val key = SmenaWidgetStore.dateKey(cursor)
                val dow = SmenaWidgetStore.isoWeekday(cursor)
                val dayLabel = "${cursor.get(Calendar.DAY_OF_MONTH)} ${SmenaWidgetStore.shortWeekday(dow, locale)}"
                views.setTextViewText(DAY_IDS[i], dayLabel)
                views.setTextColor(DAY_IDS[i], if (i == 0) Color.WHITE else dayNormalColor)

                val items = payload.days[key].orEmpty()
                if (items.isNotEmpty()) {
                    val primary = items[0]
                    val fillColor = SmenaWidgetStore.opaqueColor(primary.color)
                    views.setViewVisibility(PILL_BG_IDS[i], View.VISIBLE)
                    views.setInt(PILL_BG_IDS[i], "setColorFilter", fillColor)
                    views.setInt(PILL_BG_IDS[i], "setImageAlpha", SmenaWidgetStore.pillAlpha(primary.color))
                    views.setTextViewText(PILL_TEXT_IDS[i], primary.label)
                    views.setTextColor(PILL_TEXT_IDS[i], SmenaWidgetStore.contrastTextColor(fillColor))

                    val extraText = when {
                        items.size > 1 -> "+${items.size - 1}"
                        primary.time.isNotEmpty() -> primary.time.substringBefore('-')
                        else -> ""
                    }
                    if (extraText.isNotEmpty()) {
                        views.setViewVisibility(EXTRA_IDS[i], View.VISIBLE)
                        views.setTextViewText(EXTRA_IDS[i], extraText)
                    } else {
                        views.setViewVisibility(EXTRA_IDS[i], View.GONE)
                    }
                } else {
                    views.setViewVisibility(PILL_BG_IDS[i], View.INVISIBLE)
                    views.setTextViewText(PILL_TEXT_IDS[i], offLabel)
                    views.setTextColor(PILL_TEXT_IDS[i], mutedText)
                    views.setViewVisibility(EXTRA_IDS[i], View.GONE)
                }

                cursor.add(Calendar.DAY_OF_MONTH, 1)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
