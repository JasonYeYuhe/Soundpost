import Testing
import Foundation
import SwiftData
@testable import Soundpost

/// The demo library's clock times (M23 §4G).
///
/// The 2026-09-16 store screenshots were captured at 1:36 AM, and every card in them read
/// "1:33 AM": `DemoData.seed` placed each sample at "now minus whole days", so the time of
/// day on the store page was whenever the script happened to run. Each sample now has a
/// fixed daytime time on its own day — and none may land after the moment of seeding,
/// because a recording from the future is a state the app cannot produce.
@MainActor
struct DemoDataClockTests {
    private func seeded(at now: Date) throws -> [Capsule] {
        let context = try LargeLibrary.makeStore()
        DemoData.seed(into: context, now: now)
        try context.save()
        return try context.fetch(FetchDescriptor<Capsule>())
    }

    private func today(_ hour: Int, _ minute: Int) throws -> Date {
        try #require(Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now))
    }

    /// Seeded late at night, as the 1.9.0-era capture was: every card still reads as a
    /// daytime recording. (Seeded at noon, "now minus days" would pass this too — so the
    /// test seeds at 23:30.)
    @Test func everySampleWasRecordedInTheDaytime() throws {
        let now = try today(23, 30)
        let capsules = try seeded(at: now)
        #expect(capsules.count == 10)
        for capsule in capsules {
            let hour = Calendar.current.component(.hour, from: capsule.createdAt)
            #expect((7...19).contains(hour), "a demo capsule recorded at \(hour):xx")
            #expect(capsule.createdAt <= now)
        }
    }

    /// Seeded before this morning's samples would have happened: they move back to just
    /// before `now` rather than into the future, and the sealed one is still the newest.
    @Test func nothingIsRecordedAfterTheMomentOfSeeding() throws {
        let now = try today(1, 30)
        let capsules = try seeded(at: now)
        #expect(capsules.allSatisfy { $0.createdAt < now })
        let newest = try #require(capsules.max { $0.createdAt < $1.createdAt })
        #expect(newest.sealUntil != nil, "the sealed capsule no longer sorts to the top")
    }

    /// Every demo card had the same rolling hills, whatever it said it was. On a store page
    /// the waveform has to look like its sound, and the same on every run (M28 S3).
    @Test func eachSampleHasTheShapeOfItsSound() throws {
        let now = try today(12, 0)
        let capsules = try seeded(at: now)
        func bars(_ sound: String) throws -> [Float] {
            try #require(capsules.first { ($0.soundprintRaw ?? "").contains(sound) }).waveformSamples
        }
        func spread(_ bars: [Float]) throws -> Float { try #require(bars.max()) - (try #require(bars.min())) }

        // Rain is steady; laughter comes in bursts with near-silence between them.
        #expect(try spread(try bars("raindrop")) < 0.4)
        #expect(try spread(try bars("laughter")) > 0.7)
        // A crossing bell strikes evenly.
        let bell = try bars("train")
        let strikes = bell.indices.filter { bell[$0] > 0.85 }
        #expect(strikes.count > 5)
        #expect(Set(zip(strikes, strikes.dropFirst()).map { $1 - $0 }).count == 1)
        // Humming has no edges: neighbouring bars are close.
        let humming = try bars("water_tap_faucet")
        #expect(zip(humming, humming.dropFirst()).allSatisfy { abs($0 - $1) < 0.15 })

        #expect(capsules.allSatisfy { $0.waveformSamples.count == 56 && $0.waveformSamples.allSatisfy { (0...1).contains($0) } })
        let again = try seeded(at: now)
        #expect(Set(capsules.map(\.waveformSamples)) == Set(again.map(\.waveformSamples)))
    }

    /// The search screenshot looks for "wind", by its sound. A note about a window matched it
    /// too, and came first: on a store page that reads as a broken search (M28 S3).
    @Test func theSearchScreenshotFindsWindOnlyByItsSound() throws {
        let notes = try seeded(at: try today(12, 0)).filter { !($0.soundprintRaw ?? "").contains("wind") }.compactMap(\.note)
        #expect(!notes.isEmpty)
        #expect(notes.allSatisfy { !$0.localizedCaseInsensitiveContains(String(localized: "wind")) })
    }
}
