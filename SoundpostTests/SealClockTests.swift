import Testing
import Foundation
@testable import Soundpost

/// The humane-hour normalization at the heart of §S2: a chosen *day* becomes a
/// 09:00-local instant in the intended zone, deterministically and idempotently.
@Suite
struct SealClockTests {
    private func comps(_ date: Date, in tz: TimeZone) -> DateComponents {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
    }

    @Test func normalizesToNineLocalKeepingTheDay() {
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tokyo
        let picked = cal.date(from: DateComponents(year: 2030, month: 3, day: 14, hour: 2, minute: 47))!
        let c = comps(SealClock.normalize(picked, in: tokyo), in: tokyo)
        #expect(c.year == 2030 && c.month == 3 && c.day == 14)
        #expect(c.hour == 9 && c.minute == 0 && c.second == 0)
    }

    @Test func isIdempotent() {
        let tz = TimeZone(identifier: "Europe/London")!
        let once = SealClock.normalize(Date(timeIntervalSince1970: 2_000_000_000), in: tz)
        let twice = SealClock.normalize(once, in: tz)
        #expect(once == twice)
    }

    @Test func respectsTheIntendedZoneNotTheDeviceZone() {
        // Same instant, two zones → two distinct 09:00-local instants.
        let instant = Date(timeIntervalSince1970: 2_000_000_000)
        let tokyo = SealClock.normalize(instant, in: TimeZone(identifier: "Asia/Tokyo")!)
        let la = SealClock.normalize(instant, in: TimeZone(identifier: "America/Los_Angeles")!)
        #expect(tokyo != la)
        #expect(comps(tokyo, in: TimeZone(identifier: "Asia/Tokyo")!).hour == 9)
        #expect(comps(la, in: TimeZone(identifier: "America/Los_Angeles")!).hour == 9)
    }

    @Test func picksTheCalendarDayInTheGivenZoneAcrossMidnight() {
        // 23:33 UTC on a given day is still the *previous* day in Honolulu (UTC-10),
        // so the 09:00 instant must anchor on Honolulu's day.
        let lateUTC = Date(timeIntervalSince1970: 2_000_000_000 + 41_400)
        let honolulu = TimeZone(identifier: "Pacific/Honolulu")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = honolulu
        #expect(cal.isDate(SealClock.normalize(lateUTC, in: honolulu), inSameDayAs: lateUTC))
        #expect(comps(SealClock.normalize(lateUTC, in: honolulu), in: honolulu).hour == 9)
    }

    // MARK: Days on the calendar

    /// Dec 17, 13:00 to Dec 29, 09:00 is 11 whole 24-hour periods and 12 days on a
    /// calendar. The screen said 11.
    @Test func calendarDaysCountsDatesNotTwentyFourHourPeriods() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        func at(_ day: Int, _ hour: Int) -> Date {
            cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
        }
        #expect(SealClock.calendarDays(from: at(17, 13), to: at(29, 9), calendar: cal) == 12)
        #expect(SealClock.calendarDays(from: at(17, 8), to: at(29, 9), calendar: cal) == 12)
        #expect(SealClock.calendarDays(from: at(17, 23), to: at(18, 9), calendar: cal) == 1)
        #expect(SealClock.calendarDays(from: at(17, 9), to: at(17, 9), calendar: cal) == 1, "never “0 days”")
    }

    /// A 23-hour day is still a day: Los Angeles, Mar 7 to Mar 9, 2026.
    @Test func calendarDaysIgnoresTheClockChange() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let start = cal.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 9, minute: 30))!
        let end = cal.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 9))!
        #expect(SealClock.calendarDays(from: start, to: end, calendar: cal) == 2)
    }

    /// Santiago's clocks skip midnight on 6 September 2026, so that day starts at 01:00.
    /// Counted from the start of the day, everything recorded on it was one day short.
    @Test func calendarDaysCountsFromADayWithoutMidnight() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/Santiago")!
        let start = cal.date(from: DateComponents(year: 2026, month: 9, day: 6, hour: 15))!
        let end = cal.date(from: DateComponents(year: 2026, month: 9, day: 20, hour: 9))!
        #expect(SealClock.calendarDays(from: start, to: end, calendar: cal) == 14)
    }
}
