import Foundation
import Testing
@testable import Soundpost

/// Day counts as someone reads them: the reveal's "You captured this …", whole, in the three
/// languages, and "1 day" rather than "1 days" in English.
@MainActor
struct DayCountCopyTests {
    private nonisolated static func calendar(_ zone: String = "Asia/Tokyo") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private nonisolated static func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        calendar().date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    /// The app's own strings in one language, whatever the simulator is set to.
    private func strings(_ language: String) throws -> Bundle {
        try #require(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
    }

    // MARK: The reveal

    /// Recorded at 20:00, opened at 09:00: the last 24-hour period is never complete. By
    /// elapsed time these read "13 hours ago", "1 day ago" and "1 week ago".
    @Test(arguments: [
        (at(2026, 12, 25, 20), "yesterday"), (at(2026, 12, 24, 20), "2 days ago"),
        (at(2026, 12, 12, 20), "14 days ago"), (at(2026, 12, 26, 1), "today"),
        (at(2026, 11, 10, 20), "1 month ago"), (at(2026, 4, 26, 20), "8 months ago"),
        (at(2025, 10, 1, 20), "1 year ago"),
    ])
    func theRevealCountsCalendarDays(capture: Date, expected: String) {
        #expect(ResurfaceView.elapsedPhrase(since: capture, now: Self.at(2026, 12, 26, 9), calendar: Self.calendar(),
                                            locale: Locale(identifier: "en_US")) == expected)
    }

    /// The clocks go forward in Los Angeles on 8 March 2026: Mar 7, 09:30 to Mar 9, 09:00
    /// is 46.5 hours and two days.
    @Test func theRevealCountsADayTheClockShortened() throws {
        let calendar = Self.calendar("America/Los_Angeles")
        let capture = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 9, minute: 30)))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 9)))
        #expect(ResurfaceView.elapsedPhrase(since: capture, now: now, calendar: calendar,
                                            locale: Locale(identifier: "en_US")) == "2 days ago")
    }

    /// The phrase lands inside a sentence, and a named day has to fit it as well as a count:
    /// Japanese used to put に after it, which 昨日 and 今日 do not take.
    @Test(arguments: [
        ("en", at(2026, 12, 25, 20), "You captured this yesterday"),
        ("en", at(2026, 12, 12, 20), "You captured this 14 days ago"),
        ("ja", at(2026, 12, 26, 1), "この音を残したのは今日です"),
        ("ja", at(2026, 12, 25, 20), "この音を残したのは昨日です"),
        ("ja", at(2026, 12, 12, 20), "この音を残したのは14日前です"),
        ("zh-Hans", at(2026, 12, 26, 1), "你在今天录下了这段声音"),
        ("zh-Hans", at(2026, 12, 25, 20), "你在昨天录下了这段声音"),
        ("zh-Hans", at(2026, 12, 12, 20), "你在14天前录下了这段声音"),
    ])
    func theRevealSentenceReadsWhole(language: String, capture: Date, expected: String) throws {
        let phrase = ResurfaceView.elapsedPhrase(since: capture, now: Self.at(2026, 12, 26, 9), calendar: Self.calendar(),
                                                 locale: Locale(identifier: language))
        let sentence = String(localized: "You captured this \(phrase)", bundle: try strings(language))
        // The system writes "14 日前", with a space that may come and go between OS versions.
        #expect((language == "en" ? sentence : sentence.replacing(" ", with: "")) == expected)
    }

    // MARK: One day

    /// An echo can be set for tomorrow, so its notification and the capture screen say "1".
    @Test(arguments: [
        (1, "1 day ago, you captured this sound. Listen back.", "“morning birds” — 1 day ago. Listen back.",
         "Soundpost heard rain — 1 day ago. Listen back.", "Echoes back Jan 1 · in 1 day"),
        (2, "2 days ago, you captured this sound. Listen back.", "“morning birds” — 2 days ago. Listen back.",
         "Soundpost heard rain — 2 days ago. Listen back.", "Echoes back Jan 1 · in 2 days"),
    ])
    func englishSaysOneDayAndTwoDays(days: Int, plain: String, words: String, heard: String, capture: String) throws {
        let english = try strings("en")
        #expect(String(localized: "\(days) days ago, you captured this sound. Listen back.", bundle: english) == plain)
        #expect(String(localized: "“\("morning birds")” — \(days) days ago. Listen back.", bundle: english) == words)
        #expect(String(localized: "Soundpost heard \("rain") — \(days) days ago. Listen back.", bundle: english) == heard)
        #expect(String(localized: "Echoes back \("Jan 1") · in \(days) days", bundle: english) == capture)
    }
}
