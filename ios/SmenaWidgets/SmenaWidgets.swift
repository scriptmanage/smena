import SwiftUI
import WidgetKit
#if canImport(AppIntents)
import AppIntents
#endif

// MARK: - Constants & Storage Keys

private enum SmenaWidgetConst {
    static let appGroupSuite = "group.dev.smena.app"
    static let payloadKey = "smena_widget_data"
    static let weekOffsetKey = "smena_widget_week_offset"
    static let monthOffsetKey = "smena_widget_month_offset"

    static let weekKind = "SmenaWeekWidget"
    static let smallKind = "SmenaSmallWidget"
    static let monthKind = "SmenaMonthWidget"

    // Surface palette matched 1:1 to reference screenshot
    static let cardBase = Color(red: 0x26 / 255.0, green: 0x21 / 255.0, blue: 0x2E / 255.0)
    static let todayBadgeText = Color(red: 0x11 / 255.0, green: 0x11 / 255.0, blue: 0x11 / 255.0)
    static let darkPillText = Color(red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x18 / 255.0)
}

// MARK: - Payload Models (matching WidgetSyncService JSON schema)

private struct SmenaShiftItem: Codable, Hashable {
    let label: String
    let color: Int64
    let time: String?
    let isShared: Bool?
    let owner: String?

    var displayTime: String {
        (time ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var swiftUIColor: Color {
        Color(smenaARGB: color)
    }

    var textColor: Color {
        SmenaColorUtils.contrastTextColor(forARGB: color)
    }
}

private struct SmenaWidgetPayload: Codable {
    let generatedAt: String?
    let todayKey: String?
    let rangeStart: String?
    let rangeEnd: String?
    let firstDayOfWeek: Int?
    let localeCode: String?
    let showSharedSchedules: Bool?
    let backgroundOpacity: Double?
    let days: [String: [SmenaShiftItem]]?

    var effectiveFirstDayOfWeek: Int {
        let raw = firstDayOfWeek ?? 1
        return (1...7).contains(raw) ? raw : 1
    }

    var effectiveLocaleCode: String {
        let code = (localeCode ?? "ru").lowercased()
        return code.hasPrefix("en") ? "en" : "ru"
    }

    var effectiveOpacity: Double {
        let raw = backgroundOpacity ?? 0.92
        return min(max(raw, 0.0), 1.0)
    }

    func items(for dateKey: String) -> [SmenaShiftItem] {
        days?[dateKey] ?? []
    }
}

// MARK: - Color & Contrast Helpers

private enum SmenaColorUtils {
    private static func linearize(_ channel: Double) -> Double {
        if channel <= 0.04045 {
            return channel / 12.92
        }
        return pow((channel + 0.055) / 1.055, 2.4)
    }

    /// Relative luminance check so bright yellows get crisp dark text while
    /// cyan (#00BCD4) and indigo/periwinkle (#7986CB) keep crisp white text.
    static func contrastTextColor(forARGB value: Int64) -> Color {
        let bits = UInt32(truncatingIfNeeded: value)
        let r = linearize(Double((bits >> 16) & 0xFF) / 255.0)
        let g = linearize(Double((bits >> 8) & 0xFF) / 255.0)
        let b = linearize(Double(bits & 0xFF) / 255.0)
        let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return luminance > 0.52 ? SmenaWidgetConst.darkPillText : .white
    }
}

private extension Color {
    init(smenaARGB value: Int64) {
        let bits = UInt32(truncatingIfNeeded: value)
        let a = Double((bits >> 24) & 0xFF) / 255.0
        let r = Double((bits >> 16) & 0xFF) / 255.0
        let g = Double((bits >> 8) & 0xFF) / 255.0
        let b = Double(bits & 0xFF) / 255.0
        let alpha = a == 0.0 ? 1.0 : a
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - UTC Date Utilities (Timezone / DST-Safe)

private enum SmenaDateUtils {
    static let utcCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    static func localTodayKey(for date: Date = Date()) -> String {
        let localCal = Calendar.current
        let comps = localCal.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    static func dateKey(fromUTC date: Date) -> String {
        let comps = utcCalendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 2026
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    static func parseUTCDate(fromKey key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else {
            return nil
        }
        var comps = DateComponents()
        comps.calendar = utcCalendar
        comps.timeZone = utcCalendar.timeZone
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = 12
        return utcCalendar.date(from: comps)
    }

    static func addDays(_ count: Int, to date: Date) -> Date {
        utcCalendar.date(byAdding: .day, value: count, to: date) ?? date
    }

    static func addMonths(_ count: Int, to date: Date) -> Date {
        utcCalendar.date(byAdding: .month, value: count, to: date) ?? date
    }

    /// Converts Dart/ISO weekday (1=Mon ... 7=Sun) to Foundation Calendar weekday (1=Sun ... 7=Sat).
    static func calendarWeekday(fromISO iso: Int) -> Int {
        switch iso {
        case 1...6: return iso + 1
        case 7: return 1
        default: return 2
        }
    }

    static func startOfWeek(for date: Date, firstDayOfWeekISO: Int) -> Date {
        let targetFirst = calendarWeekday(fromISO: firstDayOfWeekISO)
        let current = utcCalendar.component(.weekday, from: date)
        let diff = (current - targetFirst + 7) % 7
        return addDays(-diff, to: date)
    }

    static func isWeekend(_ date: Date) -> Bool {
        let wd = utcCalendar.component(.weekday, from: date)
        return wd == 1 || wd == 7
    }

    static func dayNumber(of date: Date) -> Int {
        utcCalendar.component(.day, from: date)
    }

    static func monthStart(for date: Date) -> Date {
        let comps = utcCalendar.dateComponents([.year, .month], from: date)
        var start = DateComponents()
        start.calendar = utcCalendar
        start.timeZone = utcCalendar.timeZone
        start.year = comps.year
        start.month = comps.month
        start.day = 1
        start.hour = 12
        return utcCalendar.date(from: start) ?? date
    }

    static func shortWeekdayNames(firstDayOfWeekISO: Int, localeCode: String) -> [String] {
        let ru = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
        let en = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
        let base = localeCode == "en" ? en : ru
        let shift = max(0, min(6, firstDayOfWeekISO - 1))
        return (0..<7).map { base[($0 + shift) % 7] }
    }

    static func weekdayShort(for date: Date, localeCode: String) -> String {
        // Foundation weekday: 1=Sun, 2=Mon, ..., 7=Sat -> ISO index 0=Mon...6=Sun
        let wd = utcCalendar.component(.weekday, from: date)
        let isoIndex = (wd + 5) % 7
        let ru = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
        let en = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        return localeCode == "en" ? en[isoIndex] : ru[isoIndex]
    }

    static func monthTitle(for date: Date, localeCode: String) -> String {
        let comps = utcCalendar.dateComponents([.year, .month], from: date)
        let monthIndex = max(0, min(11, (comps.month ?? 1) - 1))
        let year = comps.year ?? 2026
        let ru = [
            "Январь", "Февраль", "Март", "Апрель", "Май", "Июнь",
            "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"
        ]
        let en = [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December"
        ]
        let name = localeCode == "en" ? en[monthIndex] : ru[monthIndex]
        return "\(name) \(year)"
    }

    static func shortMonth(for date: Date, localeCode: String) -> String {
        let monthIndex = max(0, min(11, utcCalendar.component(.month, from: date) - 1))
        let ru = ["янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]
        let en = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return localeCode == "en" ? en[monthIndex] : ru[monthIndex]
    }

    static func nextMidnight(after date: Date) -> Date {
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: date)
        return cal.date(byAdding: .day, value: 1, to: startOfToday) ?? date.addingTimeInterval(3600)
    }
}

// MARK: - Shared App Group Store

private enum SmenaWidgetStore {
    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: SmenaWidgetConst.appGroupSuite)
    }

    static func loadPayload() -> SmenaWidgetPayload? {
        guard let jsonString = sharedDefaults?.string(forKey: SmenaWidgetConst.payloadKey),
              let data = jsonString.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(SmenaWidgetPayload.self, from: data)
    }

    static var weekOffset: Int {
        get { sharedDefaults?.integer(forKey: SmenaWidgetConst.weekOffsetKey) ?? 0 }
        set {
            let clamped = max(-8, min(16, newValue))
            sharedDefaults?.set(clamped, forKey: SmenaWidgetConst.weekOffsetKey)
        }
    }

    static var monthOffset: Int {
        get { sharedDefaults?.integer(forKey: SmenaWidgetConst.monthOffsetKey) ?? 0 }
        set {
            let clamped = max(-2, min(6, newValue))
            sharedDefaults?.set(clamped, forKey: SmenaWidgetConst.monthOffsetKey)
        }
    }

    static func shiftWeek(by delta: Int) {
        weekOffset = weekOffset + delta
    }

    static func resetWeek() {
        weekOffset = 0
    }

    static func shiftMonth(by delta: Int) {
        monthOffset = monthOffset + delta
    }

    static func resetMonth() {
        monthOffset = 0
    }

    /// Reference sample data matching the screenshot for gallery preview & uninitialized state.
    static func placeholderPayload() -> SmenaWidgetPayload {
        let cyan: Int64 = 0xFF00BCD4
        let yellow: Int64 = 0xFFFDD835
        let periwinkle: Int64 = 0xFF7986CB
        return SmenaWidgetPayload(
            generatedAt: "2026-12-26T00:00:00Z",
            todayKey: "2026-12-26",
            rangeStart: "2026-11-26",
            rangeEnd: "2027-04-25",
            firstDayOfWeek: 7,
            localeCode: "ru",
            showSharedSchedules: true,
            backgroundOpacity: 0.92,
            days: [
                "2026-12-20": [
                    SmenaShiftItem(label: "Отец", color: cyan, time: "", isShared: true, owner: "Отец")
                ],
                "2026-12-22": [
                    SmenaShiftItem(label: "Даня (д", color: yellow, time: "08:00-20:00", isShared: false, owner: nil)
                ],
                "2026-12-23": [
                    SmenaShiftItem(label: "Даня (д", color: yellow, time: "08:00-20:00", isShared: false, owner: nil)
                ],
                "2026-12-24": [
                    SmenaShiftItem(label: "Отец", color: cyan, time: "", isShared: true, owner: "Отец")
                ],
                "2026-12-26": [
                    SmenaShiftItem(label: "Даня (н", color: periwinkle, time: "20:00-08:00", isShared: false, owner: nil)
                ],
                "2026-12-27": [
                    SmenaShiftItem(label: "Даня (н", color: periwinkle, time: "20:00-08:00", isShared: false, owner: nil)
                ],
                "2026-12-28": [
                    SmenaShiftItem(label: "Отец", color: cyan, time: "", isShared: true, owner: "Отец")
                ]
            ]
        )
    }
}

// MARK: - Interactive App Intents (iOS 17+)

#if canImport(AppIntents)
@available(iOS 17.0, *)
struct SmenaNextWeekIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Week"
    static var description = IntentDescription("Show the next week in the Smena widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        SmenaWidgetStore.shiftWeek(by: 1)
        WidgetCenter.shared.reloadTimelines(ofKind: SmenaWidgetConst.weekKind)
        return .result()
    }
}

@available(iOS 17.0, *)
struct SmenaPrevWeekIntent: AppIntent {
    static var title: LocalizedStringResource = "Previous Week"
    static var description = IntentDescription("Show the previous week in the Smena widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        SmenaWidgetStore.shiftWeek(by: -1)
        WidgetCenter.shared.reloadTimelines(ofKind: SmenaWidgetConst.weekKind)
        return .result()
    }
}

@available(iOS 17.0, *)
struct SmenaResetWeekIntent: AppIntent {
    static var title: LocalizedStringResource = "Current Week"
    static var description = IntentDescription("Return to the current week in the Smena widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        SmenaWidgetStore.resetWeek()
        WidgetCenter.shared.reloadTimelines(ofKind: SmenaWidgetConst.weekKind)
        return .result()
    }
}

@available(iOS 17.0, *)
struct SmenaNextMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Month"
    static var description = IntentDescription("Show the next month in the Smena widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        SmenaWidgetStore.shiftMonth(by: 1)
        WidgetCenter.shared.reloadTimelines(ofKind: SmenaWidgetConst.monthKind)
        return .result()
    }
}

@available(iOS 17.0, *)
struct SmenaPrevMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "Previous Month"
    static var description = IntentDescription("Show the previous month in the Smena widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        SmenaWidgetStore.shiftMonth(by: -1)
        WidgetCenter.shared.reloadTimelines(ofKind: SmenaWidgetConst.monthKind)
        return .result()
    }
}

@available(iOS 17.0, *)
struct SmenaResetMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "Current Month"
    static var description = IntentDescription("Return to the current month in the Smena widget.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        SmenaWidgetStore.resetMonth()
        WidgetCenter.shared.reloadTimelines(ofKind: SmenaWidgetConst.monthKind)
        return .result()
    }
}
#endif

// MARK: - Timeline Entry & Provider

private struct SmenaWidgetEntry: TimelineEntry {
    let date: Date
    let payload: SmenaWidgetPayload
    let todayKey: String
    let weekOffset: Int
    let monthOffset: Int
    let isPlaceholder: Bool
}

private struct SmenaTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SmenaWidgetEntry {
        let sample = SmenaWidgetStore.placeholderPayload()
        return SmenaWidgetEntry(
            date: Date(),
            payload: sample,
            todayKey: sample.todayKey ?? "2026-12-26",
            weekOffset: 0,
            monthOffset: 0,
            isPlaceholder: true
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SmenaWidgetEntry) -> Void) {
        if context.isPreview, SmenaWidgetStore.loadPayload() == nil {
            completion(placeholder(in: context))
            return
        }
        completion(makeEntry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SmenaWidgetEntry>) -> Void) {
        let now = Date()
        let entry = makeEntry(for: now)
        let refreshDate = SmenaDateUtils.nextMidnight(after: now)
        completion(Timeline(entries: [entry], policy: .after(refreshDate)))
    }

    private func makeEntry(for date: Date) -> SmenaWidgetEntry {
        if let payload = SmenaWidgetStore.loadPayload() {
            let todayKey = SmenaDateUtils.localTodayKey(for: date)
            return SmenaWidgetEntry(
                date: date,
                payload: payload,
                todayKey: todayKey,
                weekOffset: SmenaWidgetStore.weekOffset,
                monthOffset: SmenaWidgetStore.monthOffset,
                isPlaceholder: false
            )
        }
        let sample = SmenaWidgetStore.placeholderPayload()
        return SmenaWidgetEntry(
            date: date,
            payload: sample,
            todayKey: sample.todayKey ?? SmenaDateUtils.localTodayKey(for: date),
            weekOffset: 0,
            monthOffset: 0,
            isPlaceholder: true
        )
    }
}

// MARK: - iOS 15–17+ Compatibility Modifiers

private struct WidgetCardBackgroundModifier: ViewModifier {
    let color: Color

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) {
                color
            }
        } else {
            content.background(color)
        }
    }
}

private extension View {
    func smenaWidgetBackground(_ color: Color) -> some View {
        modifier(WidgetCardBackgroundModifier(color: color))
    }
}

// MARK: - Shared UI Subviews

private struct ShiftPillView: View {
    let item: SmenaShiftItem
    var fontSize: CGFloat = 10.5
    var verticalPadding: CGFloat = 3.5
    var cornerRadius: CGFloat = 5

    var body: some View {
        Text(item.label)
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundColor(item.textColor)
            .lineLimit(1)
            .truncationMode(.tail)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 2.5)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(item.swiftUIColor)
            )
    }
}

private struct DayNumberBadge: View {
    let number: Int
    let isToday: Bool
    var isDimmed: Bool = false
    var fontSize: CGFloat = 16
    var horizontalPadding: CGFloat = 9
    var verticalPadding: CGFloat = 2

    var body: some View {
        if isToday {
            Text("\(number)")
                .font(.system(size: fontSize, weight: .bold))
                .foregroundColor(SmenaWidgetConst.todayBadgeText)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background(Capsule().fill(Color.white))
        } else {
            Text("\(number)")
                .font(.system(size: fontSize, weight: .bold))
                .foregroundColor(isDimmed ? .white.opacity(0.32) : .white)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
        }
    }
}

// MARK: - 1. Hero Week Widget (systemMedium)

private struct SmenaWeekWidgetView: View {
    let entry: SmenaWidgetEntry

    private var weekDays: [Date] {
        let baseDate = SmenaDateUtils.parseUTCDate(fromKey: entry.todayKey) ?? Date()
        let shifted = SmenaDateUtils.addDays(entry.weekOffset * 7, to: baseDate)
        let start = SmenaDateUtils.startOfWeek(
            for: shifted,
            firstDayOfWeekISO: entry.payload.effectiveFirstDayOfWeek
        )
        return (0..<7).map { SmenaDateUtils.addDays($0, to: start) }
    }

    var body: some View {
        let opacity = entry.payload.effectiveOpacity
        let cardColor = SmenaWidgetConst.cardBase.opacity(opacity)
        let weekendOverlay = Color.black.opacity(0.28 * opacity)
        let days = weekDays

        ZStack {
            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, dayDate in
                    let key = SmenaDateUtils.dateKey(fromUTC: dayDate)
                    let isToday = key == entry.todayKey
                    let isWeekend = SmenaDateUtils.isWeekend(dayDate)
                    let items = entry.payload.items(for: key)
                    let leadingPad: CGFloat = index == 0 ? 7 : 1.5
                    let trailingPad: CGFloat = index == 6 ? 7 : 1.5

                    VStack(spacing: 5) {
                        dayHeader(number: SmenaDateUtils.dayNumber(of: dayDate), isToday: isToday)
                            .padding(.top, 12)

                        VStack(spacing: 3) {
                            let maxVisible = items.count > 4 ? 3 : items.count
                            ForEach(0..<maxVisible, id: \.self) { idx in
                                ShiftPillView(
                                    item: items[idx],
                                    fontSize: 10.5,
                                    verticalPadding: 4,
                                    cornerRadius: 5
                                )
                            }
                            if items.count > 4 {
                                Text("+\(items.count - 3)")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(.white.opacity(0.85))
                                    .padding(.vertical, 2)
                                    .frame(maxWidth: .infinity)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(Color.white.opacity(0.14))
                                    )
                            }
                        }
                        .padding(.leading, leadingPad)
                        .padding(.trailing, trailingPad)

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(isWeekend ? weekendOverlay : Color.clear)
                }
            }

            // Bottom navigation overlay matching reference chevron placement
            VStack {
                Spacer()
                HStack {
                    if entry.weekOffset != 0 {
                        prevWeekButton
                            .padding(.leading, 12)
                    } else {
                        Spacer().frame(width: 28)
                    }

                    Spacer()

                    if entry.weekOffset != 0, let first = days.first, let last = days.last {
                        resetWeekChip(first: first, last: last)
                    }

                    Spacer()

                    nextWeekButton
                        .padding(.trailing, 12)
                }
                .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .smenaWidgetBackground(cardColor)
    }

    @ViewBuilder
    private func dayHeader(number: Int, isToday: Bool) -> some View {
        let badge = DayNumberBadge(
            number: number,
            isToday: isToday,
            fontSize: 16,
            horizontalPadding: 9,
            verticalPadding: 2
        )
        #if canImport(AppIntents)
        if #available(iOS 17.0, *), isToday, entry.weekOffset != 0 {
            Button(intent: SmenaResetWeekIntent()) { badge }
                .buttonStyle(.plain)
        } else {
            badge
        }
        #else
        badge
        #endif
    }

    @ViewBuilder
    private var nextWeekButton: some View {
        let icon = Image(systemName: "chevron.right")
            .font(.system(size: 13.5, weight: .bold))
            .foregroundColor(.white.opacity(0.92))
            .frame(width: 28, height: 22)
            .contentShape(Rectangle())

        #if canImport(AppIntents)
        if #available(iOS 17.0, *) {
            Button(intent: SmenaNextWeekIntent()) { icon }
                .buttonStyle(.plain)
        } else {
            icon
        }
        #else
        icon
        #endif
    }

    @ViewBuilder
    private var prevWeekButton: some View {
        let icon = Image(systemName: "chevron.left")
            .font(.system(size: 13.5, weight: .bold))
            .foregroundColor(.white.opacity(0.82))
            .frame(width: 28, height: 22)
            .contentShape(Rectangle())

        #if canImport(AppIntents)
        if #available(iOS 17.0, *) {
            Button(intent: SmenaPrevWeekIntent()) { icon }
                .buttonStyle(.plain)
        } else {
            icon
        }
        #else
        icon
        #endif
    }

    @ViewBuilder
    private func resetWeekChip(first: Date, last: Date) -> some View {
        let loc = entry.payload.effectiveLocaleCode
        let labelText = "\(SmenaDateUtils.dayNumber(of: first))–\(SmenaDateUtils.dayNumber(of: last)) \(SmenaDateUtils.shortMonth(for: last, localeCode: loc))"
        let chip = Text(labelText)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(.white.opacity(0.75))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.white.opacity(0.12)))

        #if canImport(AppIntents)
        if #available(iOS 17.0, *) {
            Button(intent: SmenaResetWeekIntent()) { chip }
                .buttonStyle(.plain)
        } else {
            chip
        }
        #else
        chip
        #endif
    }
}

// MARK: - 2. Small Today & Upcoming Widget (systemSmall)

private struct SmenaSmallWidgetView: View {
    let entry: SmenaWidgetEntry

    var body: some View {
        let opacity = entry.payload.effectiveOpacity
        let cardColor = SmenaWidgetConst.cardBase.opacity(opacity)
        let loc = entry.payload.effectiveLocaleCode
        let todayDate = SmenaDateUtils.parseUTCDate(fromKey: entry.todayKey) ?? Date()
        let todayItems = entry.payload.items(for: entry.todayKey)
        let upcomingDays = (1...3).map { SmenaDateUtils.addDays($0, to: todayDate) }

        VStack(alignment: .leading, spacing: 6) {
            // Today capsule header
            HStack(spacing: 6) {
                DayNumberBadge(
                    number: SmenaDateUtils.dayNumber(of: todayDate),
                    isToday: true,
                    fontSize: 13.5,
                    horizontalPadding: 8,
                    verticalPadding: 2
                )
                Text("\(SmenaDateUtils.weekdayShort(for: todayDate, localeCode: loc)), \(SmenaDateUtils.shortMonth(for: todayDate, localeCode: loc))")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            if let primary = todayItems.first {
                HStack(spacing: 5) {
                    Text(primary.label)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(primary.textColor)
                        .lineLimit(1)
                    if !primary.displayTime.isEmpty {
                        Spacer(minLength: 2)
                        Text(primary.displayTime)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(primary.textColor.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(primary.swiftUIColor)
                )
            } else {
                Text(loc == "en" ? "Day off" : "Выходной")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
                    .padding(.vertical, 2)
            }

            Divider()
                .background(Color.white.opacity(0.12))

            // Next 3 days
            VStack(spacing: 5) {
                ForEach(upcomingDays, id: \.self) { day in
                    let key = SmenaDateUtils.dateKey(fromUTC: day)
                    let items = entry.payload.items(for: key)
                    HStack(spacing: 5) {
                        Text("\(SmenaDateUtils.dayNumber(of: day))")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(SmenaDateUtils.isWeekend(day) ? .white.opacity(0.65) : .white)
                            .frame(width: 20, alignment: .leading)

                        if let first = items.first {
                            Text(first.label)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(first.textColor)
                                .lineLimit(1)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(first.swiftUIColor)
                                )
                            if !first.displayTime.isEmpty {
                                Spacer(minLength: 2)
                                Text(first.displayTime.components(separatedBy: "-").first ?? "")
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(.white.opacity(0.6))
                                    .lineLimit(1)
                            } else {
                                Spacer(minLength: 0)
                            }
                        } else {
                            Text("—")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white.opacity(0.32))
                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .smenaWidgetBackground(cardColor)
    }
}

// MARK: - 3. Full Month Widget (systemLarge)

private struct SmenaMonthWidgetView: View {
    let entry: SmenaWidgetEntry

    private struct GridCell: Identifiable {
        let id: String
        let date: Date
        let inCurrentMonth: Bool
        let isToday: Bool
        let isWeekend: Bool
    }

    private var displayedMonth: Date {
        let today = SmenaDateUtils.parseUTCDate(fromKey: entry.todayKey) ?? Date()
        let base = SmenaDateUtils.monthStart(for: today)
        return SmenaDateUtils.addMonths(entry.monthOffset, to: base)
    }

    private var weeks: [[GridCell]] {
        let firstOfMonth = displayedMonth
        let isoFirst = entry.payload.effectiveFirstDayOfWeek
        let gridStart = SmenaDateUtils.startOfWeek(for: firstOfMonth, firstDayOfWeekISO: isoFirst)
        let targetMonth = SmenaDateUtils.utcCalendar.component(.month, from: firstOfMonth)
        let daysInMonth = SmenaDateUtils.utcCalendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30
        let leadingDays = SmenaDateUtils.utcCalendar.dateComponents([.day], from: gridStart, to: firstOfMonth).day ?? 0
        let totalCells = leadingDays + daysInMonth
        let weekCount = max(5, min(6, (totalCells + 6) / 7))

        return (0..<weekCount).map { row in
            (0..<7).map { col in
                let date = SmenaDateUtils.addDays(row * 7 + col, to: gridStart)
                let key = SmenaDateUtils.dateKey(fromUTC: date)
                let month = SmenaDateUtils.utcCalendar.component(.month, from: date)
                return GridCell(
                    id: key,
                    date: date,
                    inCurrentMonth: month == targetMonth,
                    isToday: key == entry.todayKey,
                    isWeekend: SmenaDateUtils.isWeekend(date)
                )
            }
        }
    }

    var body: some View {
        let opacity = entry.payload.effectiveOpacity
        let cardColor = SmenaWidgetConst.cardBase.opacity(opacity)
        let weekendOverlay = Color.black.opacity(0.28 * opacity)
        let loc = entry.payload.effectiveLocaleCode
        let weekdayNames = SmenaDateUtils.shortWeekdayNames(
            firstDayOfWeekISO: entry.payload.effectiveFirstDayOfWeek,
            localeCode: loc
        )
        let monthTitle = SmenaDateUtils.monthTitle(for: displayedMonth, localeCode: loc)
        let weekRows = weeks

        ZStack {
            // Full-height weekend column strips behind header + grid
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { col in
                    let sampleDate = weekRows.first?[col].date ?? Date()
                    let isWeekend = SmenaDateUtils.isWeekend(sampleDate)
                    Rectangle()
                        .fill(isWeekend ? weekendOverlay : Color.clear)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            VStack(spacing: 4) {
                // Month header bar
                HStack {
                    monthTitleButton(monthTitle)
                    Spacer()
                    HStack(spacing: 6) {
                        prevMonthButton
                        nextMonthButton
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 2)

                // Weekday header row
                HStack(spacing: 0) {
                    ForEach(Array(weekdayNames.enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.55))
                            .frame(maxWidth: .infinity)
                    }
                }

                // 5–6 week grid
                VStack(spacing: 2) {
                    ForEach(0..<weekRows.count, id: \.self) { rowIdx in
                        let row = weekRows[rowIdx]
                        HStack(spacing: 0) {
                            ForEach(Array(row.enumerated()), id: \.element.id) { colIdx, cell in
                                let items = entry.payload.items(for: cell.id)
                                let leadingPad: CGFloat = colIdx == 0 ? 5 : 1.5
                                let trailingPad: CGFloat = colIdx == 6 ? 5 : 1.5

                                VStack(spacing: 2) {
                                    DayNumberBadge(
                                        number: SmenaDateUtils.dayNumber(of: cell.date),
                                        isToday: cell.isToday,
                                        isDimmed: !cell.inCurrentMonth,
                                        fontSize: 11.5,
                                        horizontalPadding: 6,
                                        verticalPadding: 1
                                    )

                                    VStack(spacing: 2) {
                                        let visible = items.count > 2 ? 1 : items.count
                                        ForEach(0..<visible, id: \.self) { idx in
                                            ShiftPillView(
                                                item: items[idx],
                                                fontSize: 8.5,
                                                verticalPadding: 1.8,
                                                cornerRadius: 3.5
                                            )
                                            .opacity(cell.inCurrentMonth ? 1.0 : 0.45)
                                        }
                                        if items.count > 2 {
                                            Text("+\(items.count - 1)")
                                                .font(.system(size: 7.5, weight: .bold))
                                                .foregroundColor(.white.opacity(cell.inCurrentMonth ? 0.78 : 0.4))
                                        }
                                    }
                                    .padding(.leading, leadingPad)
                                    .padding(.trailing, trailingPad)

                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                                .padding(.top, 2)
                            }
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .smenaWidgetBackground(cardColor)
    }

    @ViewBuilder
    private func monthTitleButton(_ title: String) -> some View {
        let label = HStack(spacing: 5) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)
            if entry.monthOffset != 0 {
                Text(entry.payload.effectiveLocaleCode == "en" ? "Today" : "Сегодня")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(SmenaWidgetConst.todayBadgeText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.white.opacity(0.9)))
            }
        }
        #if canImport(AppIntents)
        if #available(iOS 17.0, *), entry.monthOffset != 0 {
            Button(intent: SmenaResetMonthIntent()) { label }
                .buttonStyle(.plain)
        } else {
            label
        }
        #else
        label
        #endif
    }

    @ViewBuilder
    private var prevMonthButton: some View {
        let icon = Image(systemName: "chevron.left")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white.opacity(0.85))
            .frame(width: 24, height: 22)
            .contentShape(Rectangle())
        #if canImport(AppIntents)
        if #available(iOS 17.0, *) {
            Button(intent: SmenaPrevMonthIntent()) { icon }
                .buttonStyle(.plain)
        } else {
            icon
        }
        #else
        icon
        #endif
    }

    @ViewBuilder
    private var nextMonthButton: some View {
        let icon = Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white.opacity(0.85))
            .frame(width: 24, height: 22)
            .contentShape(Rectangle())
        #if canImport(AppIntents)
        if #available(iOS 17.0, *) {
            Button(intent: SmenaNextMonthIntent()) { icon }
                .buttonStyle(.plain)
        } else {
            icon
        }
        #else
        icon
        #endif
    }
}

// MARK: - Widget Definitions & Bundle

struct SmenaWeekWidget: Widget {
    let kind: String = SmenaWidgetConst.weekKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SmenaTimelineProvider()) { entry in
            SmenaWeekWidgetView(entry: entry)
        }
        .configurationDisplayName("Smena — Неделя")
        .description("Компактная неделя с цветными сменами и переключением.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct SmenaSmallWidget: Widget {
    let kind: String = SmenaWidgetConst.smallKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SmenaTimelineProvider()) { entry in
            SmenaSmallWidgetView(entry: entry)
        }
        .configurationDisplayName("Smena — Сегодня")
        .description("Текущая смена и ближайшие 3 дня.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct SmenaMonthWidget: Widget {
    let kind: String = SmenaWidgetConst.monthKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SmenaTimelineProvider()) { entry in
            SmenaMonthWidgetView(entry: entry)
        }
        .configurationDisplayName("Smena — Месяц")
        .description("Полный календарь месяца со сменами.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct SmenaWidgetBundle: WidgetBundle {
    var body: some Widget {
        SmenaWeekWidget()
        SmenaSmallWidget()
        SmenaMonthWidget()
    }
}
