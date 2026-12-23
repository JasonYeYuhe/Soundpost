import Foundation
import Testing
@testable import Soundpost

/// The file behind the "Coming up" widget (M26): what the app writes, and what the widget
/// makes of it. The extension cannot be imported here, so everything it computes lives in
/// `UpcomingDates`, which both targets compile.
@MainActor
struct UpcomingDatesTests {
    private nonisolated static var tokyo: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }

    private nonisolated static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 9, _ minute: Int = 0) -> Date {
        tokyo.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private static let now = date(2026, 12, 23, 22)

    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "upcoming-\(UUID().uuidString).json")
    }

    private func sealed(until date: Date, note: String? = nil) throws -> Capsule {
        let capsule = Capsule()
        try capsule.transition(to: .recording)
        try capsule.transition(to: .captured)
        capsule.sealUntil = date
        capsule.note = note
        try capsule.transition(to: .sealed)
        return capsule
    }

    private func echoing(at date: Date) throws -> Capsule {
        let capsule = Capsule()
        try capsule.transition(to: .recording)
        try capsule.transition(to: .captured)
        capsule.echoAt = date
        return capsule
    }

    // MARK: What the widget says

    /// The day count is the calendar's: 22:00 to 09:00 the next morning is "tomorrow", and
    /// a date a month and some days away is never "next month".
    @Test(arguments: [
        (date(2026, 12, 23, 23), "today"), (date(2026, 12, 24), "tomorrow"), (date(2026, 12, 25), "in 2 days"),
        (date(2027, 1, 20), "in 28 days"), (date(2027, 1, 31), "in 1 month"), (date(2028, 1, 5), "in 1 year"),
        (date(2031, 12, 23), "in 5 years"),
    ])
    func theDistanceIsCountedOnTheCalendar(date: Date, expected: String) {
        #expect(UpcomingDates.distance(from: Self.now, to: date, calendar: Self.tokyo,
                                       locale: Locale(identifier: "en_US")) == expected)
    }

    /// Every midnight (the count changes) and every arrival (a date leaves the list), and
    /// nothing twice or in the past.
    @Test func itRedrawsAtEachMidnightAndEachArrival() {
        let dates = UpcomingDates(items: [.init(date: Self.date(2026, 12, 20), kind: .echo),
                                          .init(date: Self.date(2026, 12, 25), kind: .seal),
                                          .init(date: Self.date(2027, 6, 1), kind: .seal)])
        let redraws = dates.redraws(from: Self.now, calendar: Self.tokyo)
        let midnights = [24, 25, 26, 27, 28, 29, 30].map { Self.date(2026, 12, $0, 0) }
        #expect(redraws == ([Self.now, Self.date(2026, 12, 25)] + midnights).sorted())
    }

    /// At the instant a date arrives, it is no longer coming up.
    @Test func aDateLeavesTheListWhenItArrives() {
        let first = UpcomingDates.Item(date: Self.date(2026, 12, 25), kind: .echo)
        let second = UpcomingDates.Item(date: Self.date(2027, 1, 20), kind: .seal)
        let dates = UpcomingDates(items: [second, first])
        #expect(dates.next(after: Self.now, limit: 3) == [first, second])
        #expect(dates.next(after: Self.now, limit: 1) == [first])
        #expect(dates.next(after: first.date, limit: 3) == [second])
    }

    // MARK: What the app writes

    /// Sealed and echoing capsules, nearest first, and a file that holds dates and kinds
    /// only: not the note, not the capsule's id.
    @Test func theFileHoldsDatesAndKindsAndNothingElse() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        let seal = try sealed(until: Self.date(2027, 1, 20), note: "for my birthday")
        let echo = try echoing(at: Self.date(2026, 12, 30))
        UpcomingDatesPublisher(fileURL: file, reload: {}).publish([seal, echo], now: Self.now)

        let written = try #require(UpcomingDates.read(from: file))
        #expect(written.items == [.init(date: Self.date(2026, 12, 30), kind: .echo),
                                  .init(date: Self.date(2027, 1, 20), kind: .seal)])
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        #expect(Set(json.keys) == ["version", "items"])
        let items = try #require(json["items"] as? [[String: Any]])
        #expect(items.count == 2 && items.allSatisfy { Set($0.keys) == ["date", "kind"] }, "\(items)")
    }

    /// The widget is asked to redraw when its dates changed, and only then.
    @Test func itReloadsTheWidgetOnlyWhenTheDatesChange() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        var reloads = 0
        let publisher = UpcomingDatesPublisher(fileURL: file, reload: { reloads += 1 })
        let capsule = try sealed(until: Self.date(2027, 1, 20))
        publisher.publish([capsule], now: Self.now)
        #expect(reloads == 1)
        capsule.note = "an edit that moves no date"
        publisher.publish([capsule], now: Self.now)
        #expect(reloads == 1)
        publisher.publish([], now: Self.now)
        #expect(reloads == 2)
        #expect(UpcomingDates.read(from: file)?.items.isEmpty == true, "an empty library is a written, empty list")
    }

    /// Not written yet, damaged and a newer format all read as "nothing known", which the
    /// widget says differently from "nothing is coming up".
    @Test func anUnreadableFileIsNotAnEmptyList() throws {
        #expect(UpcomingDates.read(from: nil) == nil)
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(UpcomingDates.read(from: file) == nil)
        try Data("{".utf8).write(to: file)
        #expect(UpcomingDates.read(from: file) == nil)
        try UpcomingDates(version: UpcomingDates.currentVersion + 1, items: []).write(to: file)
        #expect(UpcomingDates.read(from: file) == nil)
    }

    /// The real `sync` writes the file, with notifications and the server out of the picture.
    @Test func aSyncWritesTheDates() async throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        let store = try TestSupport.isolatedStore()
        let capsule = try sealed(until: Self.date(2027, 1, 20))
        store.context.insert(capsule)
        try store.save()
        let coordinator = NotificationCoordinator(center: HoldingCenter(), delivery: nil,
                                                  upcomingDates: UpcomingDatesPublisher(fileURL: file, reload: {}))
        await coordinator.sync(capsules: try store.all(), in: store.context, now: Self.now)
        #expect(UpcomingDates.read(from: file)?.items == [.init(date: Self.date(2027, 1, 20), kind: .seal)])
    }
}
