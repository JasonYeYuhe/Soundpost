import Foundation

// What the "Coming up" widget may know, in the one file the app and the widget extension
// both compile (M26). The app writes it; the extension only reads it.

/// The next days a capsule opens or echoes: **dates and which of the two, nothing else**.
/// No capsule id, note, place, sound or count, so there is nothing here a Home Screen
/// should not show. Written to the App Group as one small file; the store never goes there.
struct UpcomingDates: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable { case seal, echo }

    struct Item: Codable, Hashable, Sendable {
        let date: Date
        let kind: Kind
    }

    static let group = "group.com.soundpost.Soundpost"
    /// Never change it once shipped: a placed widget is bound to its kind.
    static let widgetKind = "com.soundpost.Soundpost.widget.comingUp"
    static let currentVersion = 1
    /// More than the three a widget shows, so it stays right after some have passed
    /// without the app being opened.
    static let limit = 12
    /// How many days ahead one timeline covers. After that WidgetKit asks again.
    static let timelineDays = 7

    var version = currentVersion
    let items: [Item]

    /// `nil` when the build has no App Group (an unsigned build, a preview).
    static func fileURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appending(path: "upcoming-dates.json")
    }

    /// `nil` when nothing readable is there: not written yet, damaged, or a newer format.
    static func read(from url: URL?) -> UpcomingDates? {
        guard let url, let data = try? Data(contentsOf: url),
              let dates = try? JSONDecoder().decode(UpcomingDates.self, from: data),
              dates.version == currentVersion else { return nil }
        return dates
    }

    func write(to url: URL) throws {
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }

    /// The nearest items still ahead of `moment`.
    func next(after moment: Date, limit: Int) -> [Item] {
        Array(items.filter { $0.date > moment }.sorted { $0.date < $1.date }.prefix(limit))
    }

    /// When the widget must redraw: now, each midnight (the "in N days" changes), and
    /// the moment each date arrives (it leaves the list).
    func redraws(from now: Date, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let midnights = (1...Self.timelineDays).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let arrivals = items.map(\.date).filter { $0 > now && $0 < (midnights.last ?? now) }
        return Set([now] + midnights + arrivals).sorted()
    }

    /// "tomorrow", "in 28 days", "in 2 years", and for a past date "yesterday", "14 days ago":
    /// counted on the calendar, like every other day count in the app
    /// (`SealClock.calendarDays`), not in 24-hour periods.
    static func distance(from now: Date, to date: Date, calendar: Calendar = .current,
                         locale: Locale = .autoupdatingCurrent) -> String {
        let apart = calendarDistance([.year, .month, .day], from: now, to: date, calendar: calendar)
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        formatter.locale = locale
        formatter.calendar = calendar
        // Named only for yesterday, today and tomorrow. "next month" and "last year" would be
        // wrong for a date a month and some days, or a year and some months, away.
        let isNear = (apart.year ?? 0) == 0 && (apart.month ?? 0) == 0 && abs(apart.day ?? 0) <= 1
        formatter.dateTimeStyle = isNear ? .named : .numeric
        return formatter.localizedString(from: isNear ? DateComponents(day: apart.day ?? 0) : apart)
    }

    /// How far apart two dates are on the calendar, whatever the hour of each: both are taken
    /// at noon. Not at the start of the day, which is 01:00 where the clocks skip midnight
    /// (Chile, Egypt): every count from such a day came out one short.
    static func calendarDistance(_ units: Set<Calendar.Component>, from start: Date, to end: Date,
                                 calendar: Calendar) -> DateComponents {
        func noon(_ date: Date) -> Date {
            calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        }
        return calendar.dateComponents(units, from: noon(start), to: noon(end))
    }
}
