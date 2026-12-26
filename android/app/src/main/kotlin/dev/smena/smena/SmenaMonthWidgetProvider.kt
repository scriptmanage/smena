package dev.smena.smena

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import java.util.GregorianCalendar

class SmenaMonthWidgetProvider : AppWidgetProvider() {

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
            SmenaWidgetStore.removeMonthOffset(context, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action != ACTION_MONTH_PREV && action != ACTION_MONTH_NEXT && action != ACTION_MONTH_RESET) {
            return
        }
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return

        val current = SmenaWidgetStore.getMonthOffset(context, appWidgetId)
        val next = when (action) {
            ACTION_MONTH_PREV -> current - 1
            ACTION_MONTH_NEXT -> current + 1
            ACTION_MONTH_RESET -> 0
            else -> current
        }
        SmenaWidgetStore.setMonthOffset(context, appWidgetId, next)
        updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
    }

    companion object {
        const val ACTION_MONTH_PREV = "dev.smena.app.widget.ACTION_MONTH_PREV"
        const val ACTION_MONTH_NEXT = "dev.smena.app.widget.ACTION_MONTH_NEXT"
        const val ACTION_MONTH_RESET = "dev.smena.app.widget.ACTION_MONTH_RESET"
        private const val MAX_PILLS_PER_CELL = 2

        private val WEEKEND_IDS = intArrayOf(
            R.id.month_weekend_0,
            R.id.month_weekend_1,
            R.id.month_weekend_2,
            R.id.month_weekend_3,
            R.id.month_weekend_4,
            R.id.month_weekend_5,
            R.id.month_weekend_6,
        )
        private val WD_IDS = intArrayOf(
            R.id.month_wd_0,
            R.id.month_wd_1,
            R.id.month_wd_2,
            R.id.month_wd_3,
            R.id.month_wd_4,
            R.id.month_wd_5,
            R.id.month_wd_6,
        )
        private val TODAY_IDS = intArrayOf(
            R.id.month_today_0, R.id.month_today_1, R.id.month_today_2, R.id.month_today_3,
            R.id.month_today_4, R.id.month_today_5, R.id.month_today_6, R.id.month_today_7,
            R.id.month_today_8, R.id.month_today_9, R.id.month_today_10, R.id.month_today_11,
            R.id.month_today_12, R.id.month_today_13, R.id.month_today_14, R.id.month_today_15,
            R.id.month_today_16, R.id.month_today_17, R.id.month_today_18, R.id.month_today_19,
            R.id.month_today_20, R.id.month_today_21, R.id.month_today_22, R.id.month_today_23,
            R.id.month_today_24, R.id.month_today_25, R.id.month_today_26, R.id.month_today_27,
            R.id.month_today_28, R.id.month_today_29, R.id.month_today_30, R.id.month_today_31,
            R.id.month_today_32, R.id.month_today_33, R.id.month_today_34, R.id.month_today_35,
            R.id.month_today_36, R.id.month_today_37, R.id.month_today_38, R.id.month_today_39,
            R.id.month_today_40, R.id.month_today_41,
        )
        private val DAY_IDS = intArrayOf(
            R.id.month_day_0, R.id.month_day_1, R.id.month_day_2, R.id.month_day_3,
            R.id.month_day_4, R.id.month_day_5, R.id.month_day_6, R.id.month_day_7,
            R.id.month_day_8, R.id.month_day_9, R.id.month_day_10, R.id.month_day_11,
            R.id.month_day_12, R.id.month_day_13, R.id.month_day_14, R.id.month_day_15,
            R.id.month_day_16, R.id.month_day_17, R.id.month_day_18, R.id.month_day_19,
            R.id.month_day_20, R.id.month_day_21, R.id.month_day_22, R.id.month_day_23,
            R.id.month_day_24, R.id.month_day_25, R.id.month_day_26, R.id.month_day_27,
            R.id.month_day_28, R.id.month_day_29, R.id.month_day_30, R.id.month_day_31,
            R.id.month_day_32, R.id.month_day_33, R.id.month_day_34, R.id.month_day_35,
            R.id.month_day_36, R.id.month_day_37, R.id.month_day_38, R.id.month_day_39,
            R.id.month_day_40, R.id.month_day_41,
        )
        private val PILLS_IDS = intArrayOf(
            R.id.month_pills_0, R.id.month_pills_1, R.id.month_pills_2, R.id.month_pills_3,
            R.id.month_pills_4, R.id.month_pills_5, R.id.month_pills_6, R.id.month_pills_7,
            R.id.month_pills_8, R.id.month_pills_9, R.id.month_pills_10, R.id.month_pills_11,
            R.id.month_pills_12, R.id.month_pills_13, R.id.month_pills_14, R.id.month_pills_15,
            R.id.month_pills_16, R.id.month_pills_17, R.id.month_pills_18, R.id.month_pills_19,
            R.id.month_pills_20, R.id.month_pills_21, R.id.month_pills_22, R.id.month_pills_23,
            R.id.month_pills_24, R.id.month_pills_25, R.id.month_pills_26, R.id.month_pills_27,
            R.id.month_pills_28, R.id.month_pills_29, R.id.month_pills_30, R.id.month_pills_31,
            R.id.month_pills_32, R.id.month_pills_33, R.id.month_pills_34, R.id.month_pills_35,
            R.id.month_pills_36, R.id.month_pills_37, R.id.month_pills_38, R.id.month_pills_39,
            R.id.month_pills_40, R.id.month_pills_41,
        )

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val payload = SmenaWidgetStore.loadPayload(context)
            val monthOffset = SmenaWidgetStore.getMonthOffset(context, appWidgetId)
            val today = SmenaWidgetStore.todayCalendar()
            val todayKey = SmenaWidgetStore.dateKey(today)

            val targetMonth = GregorianCalendar(
                today.get(Calendar.YEAR),
                today.get(Calendar.MONTH),
                1,
            )
            targetMonth.add(Calendar.MONTH, monthOffset)
            val displayYear = targetMonth.get(Calendar.YEAR)
            val displayMonth = targetMonth.get(Calendar.MONTH)

            val views = RemoteViews(context.packageName, R.layout.widget_month)
            val cardAlpha = SmenaWidgetStore.cardAlpha(payload.backgroundOpacity)
            val wkndAlpha = SmenaWidgetStore.weekendAlpha(payload.backgroundOpacity)
            views.setInt(R.id.widget_month_card_bg, "setImageAlpha", cardAlpha)

            // Tap card opens app; month title resets to current month when navigated away
            val baseReq = 20000 + appWidgetId * 10
            views.setOnClickPendingIntent(
                R.id.widget_month_root,
                SmenaWidgetStore.launchAppPendingIntent(context, baseReq),
            )
            views.setOnClickPendingIntent(
                R.id.month_prev_btn,
                SmenaWidgetStore.actionPendingIntent(
                    context,
                    SmenaMonthWidgetProvider::class.java,
                    ACTION_MONTH_PREV,
                    appWidgetId,
                    baseReq + 1,
                ),
            )
            views.setOnClickPendingIntent(
                R.id.month_next_btn,
                SmenaWidgetStore.actionPendingIntent(
                    context,
                    SmenaMonthWidgetProvider::class.java,
                    ACTION_MONTH_NEXT,
                    appWidgetId,
                    baseReq + 2,
                ),
            )
            if (monthOffset != 0) {
                views.setOnClickPendingIntent(
                    R.id.month_title,
                    SmenaWidgetStore.actionPendingIntent(
                        context,
                        SmenaMonthWidgetProvider::class.java,
                        ACTION_MONTH_RESET,
                        appWidgetId,
                        baseReq + 3,
                    ),
                )
            } else {
                views.setOnClickPendingIntent(
                    R.id.month_title,
                    SmenaWidgetStore.launchAppPendingIntent(context, baseReq + 3),
                )
            }

            views.setTextViewText(
                R.id.month_title,
                SmenaWidgetStore.monthTitle(displayYear, displayMonth, payload.localeCode),
            )

            // Weekday headers & weekend column strips
            val firstDow = payload.firstDayOfWeek
            val wdNormal = Color.parseColor("#99FFFFFF")
            val wdWeekend = Color.parseColor("#CCFFFFFF")
            for (col in 0 until 7) {
                val isoDow = ((firstDow - 1 + col) % 7) + 1
                val isWknd = isoDow == 6 || isoDow == 7
                views.setTextViewText(
                    WD_IDS[col],
                    SmenaWidgetStore.shortWeekday(isoDow, payload.localeCode),
                )
                views.setTextColor(WD_IDS[col], if (isWknd) wdWeekend else wdNormal)
                if (isWknd) {
                    views.setViewVisibility(WEEKEND_IDS[col], View.VISIBLE)
                    views.setInt(WEEKEND_IDS[col], "setImageAlpha", wkndAlpha)
                } else {
                    views.setViewVisibility(WEEKEND_IDS[col], View.INVISIBLE)
                }
            }

            // Fill 6x7 calendar cells
            val cursor = SmenaWidgetStore.startOfWeek(targetMonth, firstDow, 0)
            val todayTextColor = Color.parseColor("#111111")
            val outOfMonthColor = Color.parseColor("#5CFFFFFF")

            for (idx in 0 until 42) {
                val key = SmenaWidgetStore.dateKey(cursor)
                val inMonth = cursor.get(Calendar.MONTH) == displayMonth &&
                    cursor.get(Calendar.YEAR) == displayYear
                val isToday = key == todayKey

                views.setTextViewText(DAY_IDS[idx], cursor.get(Calendar.DAY_OF_MONTH).toString())
                views.setViewVisibility(TODAY_IDS[idx], if (isToday) View.VISIBLE else View.INVISIBLE)
                views.setTextColor(
                    DAY_IDS[idx],
                    when {
                        isToday -> todayTextColor
                        inMonth -> Color.WHITE
                        else -> outOfMonthColor
                    },
                )

                views.removeAllViews(PILLS_IDS[idx])
                val items = payload.days[key].orEmpty()
                val count = items.size.coerceAtMost(MAX_PILLS_PER_CELL)
                for (p in 0 until count) {
                    val item = items[p]
                    val pill = RemoteViews(context.packageName, R.layout.widget_month_pill)
                    val fillColor = SmenaWidgetStore.opaqueColor(item.color)
                    val alpha = SmenaWidgetStore.pillAlpha(item.color, dimmed = !inMonth)
                    pill.setInt(R.id.month_pill_bg, "setColorFilter", fillColor)
                    pill.setInt(R.id.month_pill_bg, "setImageAlpha", alpha)
                    val text = if (p == MAX_PILLS_PER_CELL - 1 && items.size > MAX_PILLS_PER_CELL) {
                        "${item.label}+"
                    } else {
                        item.label
                    }
                    pill.setTextViewText(R.id.month_pill_text, text)
                    val contrast = SmenaWidgetStore.contrastTextColor(fillColor)
                    pill.setTextColor(
                        R.id.month_pill_text,
                        if (inMonth) contrast else (contrast and 0x00FFFFFF) or 0xB3000000.toInt(),
                    )
                    views.addView(PILLS_IDS[idx], pill)
                }

                cursor.add(Calendar.DAY_OF_MONTH, 1)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
