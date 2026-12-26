package dev.smena.smena

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import org.json.JSONObject
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.Locale
import kotlin.math.pow

data class WidgetShiftItem(
    val label: String,
    val color: Int,
    val time: String,
    val isShared: Boolean,
    val owner: String?,
)

data class WidgetPayload(
    val firstDayOfWeek: Int,
    val localeCode: String,
    val showSharedSchedules: Boolean,
    val backgroundOpacity: Double,
    val days: Map<String, List<WidgetShiftItem>>,
)

object SmenaWidgetStore {
    const val CHANNEL_NAME = "dev.smena.app/widget"
    private const val PREFS_NAME = "smena_widget_prefs"
    private const val KEY_PAYLOAD_JSON = "widget_payload_json"
    private const val KEY_WEEK_OFFSET_PREFIX = "week_offset_"
    private const val KEY_MONTH_OFFSET_PREFIX = "month_offset_"
    private const val DEFAULT_COLOR = 0xFF7B7DFF.toInt()

    private val MONTHS_RU = arrayOf(
        "Январь", "Февраль", "Март", "Апрель", "Май", "Июнь",
        "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь",
    )
    private val MONTHS_EN = arrayOf(
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    )
    private val MONTHS_SHORT_RU = arrayOf(
        "янв", "фев", "мар", "апр", "май", "июн",
        "июл", "авг", "сен", "окт", "ноя", "дек",
    )
    private val MONTHS_SHORT_EN = arrayOf(
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    )
    private val WEEKDAYS_RU = arrayOf("Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс")
    private val WEEKDAYS_EN = arrayOf("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun savePayloadJson(context: Context, json: String) {
        prefs(context).edit().putString(KEY_PAYLOAD_JSON, json).apply()
    }

    fun loadPayload(context: Context): WidgetPayload {
        val defaultLocale = if (Locale.getDefault().language == "en") "en" else "ru"
        val raw = prefs(context).getString(KEY_PAYLOAD_JSON, null)
        if (raw.isNullOrBlank()) {
            return WidgetPayload(
                firstDayOfWeek = 1,
                localeCode = defaultLocale,
                showSharedSchedules = true,
                backgroundOpacity = 0.92,
                days = emptyMap(),
            )
        }
        return try {
            val root = JSONObject(raw)
            val rawFirst = root.optInt("firstDayOfWeek", 1)
            val firstDay = if (rawFirst == 1 || rawFirst == 6 || rawFirst == 7) rawFirst else 1
            val locale = if (root.optString("localeCode", defaultLocale) == "en") "en" else "ru"
            val showShared = root.optBoolean("showSharedSchedules", true)
            val rawOpacity = root.optDouble("backgroundOpacity", 0.92)
            val opacity = if (rawOpacity.isNaN()) 0.92 else rawOpacity.coerceIn(0.0, 1.0)

            val daysMap = mutableMapOf<String, List<WidgetShiftItem>>()
            val daysObj = root.optJSONObject("days")
            if (daysObj != null) {
                val keys = daysObj.keys()
                while (keys.hasNext()) {
                    val key = keys.next()
                    val arr = daysObj.optJSONArray(key) ?: continue
                    val items = mutableListOf<WidgetShiftItem>()
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val label = obj.optString("label", "").trim()
                        if (label.isEmpty()) continue
                        val color = obj.optLong("color", DEFAULT_COLOR.toLong() and 0xFFFFFFFFL).toInt()
                        val time = obj.optString("time", "").trim()
                        val isShared = obj.optBoolean("isShared", false)
                        val owner = if (obj.isNull("owner")) {
                            null
                        } else {
                            obj.optString("owner", "").trim().ifEmpty { null }
                        }
                        items.add(
                            WidgetShiftItem(
                                label = label,
                                color = color,
                                time = time,
                                isShared = isShared,
                                owner = owner,
                            ),
                        )
                    }
                    if (items.isNotEmpty()) {
                        daysMap[key] = items
                    }
                }
            }

            WidgetPayload(
                firstDayOfWeek = firstDay,
                localeCode = locale,
                showSharedSchedules = showShared,
                backgroundOpacity = opacity,
                days = daysMap,
            )
        } catch (_: Exception) {
            WidgetPayload(
                firstDayOfWeek = 1,
                localeCode = defaultLocale,
                showSharedSchedules = true,
                backgroundOpacity = 0.92,
                days = emptyMap(),
            )
        }
    }

    fun getWeekOffset(context: Context, appWidgetId: Int): Int =
        prefs(context).getInt(KEY_WEEK_OFFSET_PREFIX + appWidgetId, 0)

    fun setWeekOffset(context: Context, appWidgetId: Int, offset: Int) {
        prefs(context).edit().putInt(KEY_WEEK_OFFSET_PREFIX + appWidgetId, offset).apply()
    }

    fun removeWeekOffset(context: Context, appWidgetId: Int) {
        prefs(context).edit().remove(KEY_WEEK_OFFSET_PREFIX + appWidgetId).apply()
    }

    fun getMonthOffset(context: Context, appWidgetId: Int): Int =
        prefs(context).getInt(KEY_MONTH_OFFSET_PREFIX + appWidgetId, 0)

    fun setMonthOffset(context: Context, appWidgetId: Int, offset: Int) {
        prefs(context).edit().putInt(KEY_MONTH_OFFSET_PREFIX + appWidgetId, offset).apply()
    }

    fun removeMonthOffset(context: Context, appWidgetId: Int) {
        prefs(context).edit().remove(KEY_MONTH_OFFSET_PREFIX + appWidgetId).apply()
    }

    fun todayCalendar(): Calendar = cloneDateOnly(GregorianCalendar())

    fun cloneDateOnly(source: Calendar): Calendar = GregorianCalendar(
        source.get(Calendar.YEAR),
        source.get(Calendar.MONTH),
        source.get(Calendar.DAY_OF_MONTH),
    )

    fun dateKey(cal: Calendar): String = String.format(
        Locale.US,
        "%04d-%02d-%02d",
        cal.get(Calendar.YEAR),
        cal.get(Calendar.MONTH) + 1,
        cal.get(Calendar.DAY_OF_MONTH),
    )

    /** Returns ISO weekday: 1 = Monday .. 6 = Saturday, 7 = Sunday. */
    fun isoWeekday(cal: Calendar): Int = when (cal.get(Calendar.DAY_OF_WEEK)) {
        Calendar.MONDAY -> 1
        Calendar.TUESDAY -> 2
        Calendar.WEDNESDAY -> 3
        Calendar.THURSDAY -> 4
        Calendar.FRIDAY -> 5
        Calendar.SATURDAY -> 6
        Calendar.SUNDAY -> 7
        else -> 1
    }

    fun isWeekend(cal: Calendar): Boolean {
        val dow = isoWeekday(cal)
        return dow == 6 || dow == 7
    }

    fun startOfWeek(today: Calendar, firstDayOfWeek: Int, weekOffset: Int): Calendar {
        val cal = cloneDateOnly(today)
        val first = if (firstDayOfWeek == 1 || firstDayOfWeek == 6 || firstDayOfWeek == 7) {
            firstDayOfWeek
        } else {
            1
        }
        val diff = (isoWeekday(cal) - first + 7) % 7
        cal.add(Calendar.DAY_OF_MONTH, -diff + weekOffset * 7)
        return cal
    }

    fun monthTitle(year: Int, monthZeroBased: Int, localeCode: String): String {
        val months = if (localeCode == "en") MONTHS_EN else MONTHS_RU
        val idx = monthZeroBased.coerceIn(0, 11)
        return "${months[idx]} $year"
    }

    fun shortMonth(monthZeroBased: Int, localeCode: String): String {
        val months = if (localeCode == "en") MONTHS_SHORT_EN else MONTHS_SHORT_RU
        return months[monthZeroBased.coerceIn(0, 11)]
    }

    fun shortWeekday(isoDow: Int, localeCode: String): String {
        val wds = if (localeCode == "en") WEEKDAYS_EN else WEEKDAYS_RU
        return wds[(isoDow - 1).coerceIn(0, 6)]
    }

    fun cardAlpha(opacity: Double): Int =
        (opacity.coerceIn(0.0, 1.0) * 255.0).toInt().coerceIn(0, 255)

    fun weekendAlpha(opacity: Double): Int =
        (opacity.coerceIn(0.0, 1.0) * 0.29 * 255.0).toInt().coerceIn(0, 255)

    fun opaqueColor(argb: Int): Int = argb or 0xFF000000.toInt()

    fun pillAlpha(argb: Int, dimmed: Boolean = false): Int {
        val rawAlpha = (argb ushr 24) and 0xFF
        val base = if (rawAlpha == 0) 255 else rawAlpha
        return if (dimmed) (base * 0.55).toInt().coerceIn(0, 255) else base
    }

    fun contrastTextColor(bgArgb: Int): Int {
        val r = linearize(((bgArgb shr 16) and 0xFF) / 255.0)
        val g = linearize(((bgArgb shr 8) and 0xFF) / 255.0)
        val b = linearize((bgArgb and 0xFF) / 255.0)
        val luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return if (luminance > 0.52) Color.parseColor("#141418") else Color.WHITE
    }

    private fun linearize(c: Double): Double =
        if (c <= 0.03928) c / 12.92 else ((c + 0.055) / 1.055).pow(2.4)

    fun launchAppPendingIntent(context: Context, requestCode: Int): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun actionPendingIntent(
        context: Context,
        receiverClass: Class<*>,
        action: String,
        appWidgetId: Int,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, receiverClass).apply {
            this.action = action
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun updateAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val weekIds = manager.getAppWidgetIds(
            ComponentName(context, SmenaWeekWidgetProvider::class.java),
        )
        for (id in weekIds) {
            SmenaWeekWidgetProvider.updateWidget(context, manager, id)
        }

        val smallIds = manager.getAppWidgetIds(
            ComponentName(context, SmenaSmallWidgetProvider::class.java),
        )
        for (id in smallIds) {
            SmenaSmallWidgetProvider.updateWidget(context, manager, id)
        }

        val monthIds = manager.getAppWidgetIds(
            ComponentName(context, SmenaMonthWidgetProvider::class.java),
        )
        for (id in monthIds) {
            SmenaMonthWidgetProvider.updateWidget(context, manager, id)
        }
    }
}
