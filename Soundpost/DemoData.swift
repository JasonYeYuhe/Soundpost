#if DEBUG
import Foundation
import SwiftData

/// Debug-only sample data for screenshots/manual review. Used ONLY when the app
/// is launched with `-seedSampleData`, via a throwaway in-memory container — it
/// never touches the user's real store.
enum DemoData {
    @MainActor
    static let container: ModelContainer = {
        // **Is** the production schema, rather than a hand-kept copy of its entity
        // list (M18 §4H). A screenshot build that reaches Settings would otherwise
        // trap the moment the Listening toggle wrote a record for an entity this
        // container had never heard of — and the copy would fall behind silently, the
        // way every other list derived from `Schema([...])` by hand has.
        // **`cloudKitDatabase: .none` is load-bearing, and its absence was a live
        // data-loss-shaped bug.** `isStoredInMemoryOnly: true` sounds like it settles
        // the question and does not: the CloudKit parameter defaults to `.automatic`,
        // and because the app carries the iCloud entitlement SwiftData spins up a
        // mirroring delegate for this store too. So the "throwaway" demo library was
        // **exporting its six sample capsules into the real user's iCloud**, from
        // where the production container imported them straight back — one copy per
        // `-seedSampleData` launch, in their actual gallery, on every device.
        //
        // `SoundpostModelContainer` documents this exact trap on its own rung 2 and
        // fixes it there; this container never got the same line. Found 2026-08-31
        // by reading a device's store during an unrelated sync test, after twelve
        // demo capsules and a demo correction had reached a real account.
        let container = try! ModelContainer(
            for: SoundpostModelContainer.productionSchema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true,
                                               cloudKitDatabase: .none)
        )
        grantStandingForScreenshots()
        seed(into: container.mainContext)
        return container
    }()

    @MainActor
    /// **Standing, for the screenshot build only** (M19 §4A).
    ///
    /// Every surface that names a sound is gated on
    /// `SoundAnalysisPreferences.mayReveal`, which is `isEnabled && hasStanding`, and
    /// `hasStanding` is set on the production launch path from
    /// `answered || hasRecordedHere`. A demo library is **seeded**, not recorded, so
    /// neither is true and a `-seedSampleData` build shows no "Soundpost heard" line
    /// anywhere — including on the note-less sample above, which exists for no other
    /// reason than to show one. `seed`'s own comment has claimed otherwise on every
    /// clean machine since M17.
    ///
    /// Granting it is honest here in a way it would not be in the real app: there is
    /// no person whose answer this could be overriding, because there is no person and
    /// no library — the capsules are fictional and the store is in memory. And it
    /// writes to `SoundAnalysisPreferences.demoSuiteName`, so a screenshot run leaves
    /// nothing behind for a device that later opens the app for real.
    static func grantStandingForScreenshots() {
        SoundAnalysisPreferences.isEnabled = true
        SoundAnalysisPreferences.hasStanding = true
    }

    // The shape of each sound, for bar 0…55 (M28 S3). Fixed functions, no randomness, so two
    // screenshot runs match.

    /// Steady, with small drops.
    private static func rain(_ i: Int) -> Double {
        0.46 + 0.09 * sin(Double(i) * 2.3) + 0.07 * sin(Double(i) * 5.1)
    }
    /// Bursts of quick "ha-ha", and near-silence between them.
    private static func laughter(_ i: Int) -> Double {
        let burst = max(0, sin(Double(i) * 0.36 + 0.4))
        return 0.07 + 0.88 * burst * (i.isMultiple(of: 2) ? 1 : 0.55)
    }
    /// A crossing bell: a strike every seventh bar, dying away.
    private static func bell(_ i: Int) -> Double { 0.06 + 0.88 * exp(-0.5 * Double(i % 7)) }
    /// Slow and smooth.
    private static func humming(_ i: Int) -> Double {
        0.42 + 0.24 * sin(Double(i) * 0.19 - 0.6) + 0.1 * sin(Double(i) * 0.43)
    }
    /// Short calls over a quiet morning.
    private static func birds(_ i: Int) -> Double {
        let call = [0, 1, 2, 11, 12, 13, 14, 25, 26, 33, 34, 35, 47, 48, 49, 50].contains(i)
        return call ? 0.62 + 0.26 * sin(Double(i) * 2.1) : 0.11 + 0.03 * sin(Double(i) * 1.7)
    }
    /// Three waves that swell, break and draw back.
    private static func waves(_ i: Int) -> Double {
        let phase = (Double(i) / 18.7).truncatingRemainder(dividingBy: 1)
        return 0.16 + 0.7 * pow(sin(.pi * pow(phase, 0.7)), 2) + 0.05 * sin(Double(i) * 2.7)
    }
    /// Gusts, no two alike.
    private static func wind(_ i: Int) -> Double {
        0.2 + 0.38 * pow(sin(Double(i) * 0.11 + 0.3), 2) + 0.26 * pow(sin(Double(i) * 0.29), 2)
            + 0.05 * sin(Double(i) * 2.9)
    }

    /// - Parameter now: the moment the library is seeded at; tests pass a fixed one.
    static func seed(into context: ModelContext, now: Date = .now) {
        // Localized so screenshots read natively in every store locale.
        //
        // `sounds` are classifier identifiers, seeded so the demo library shows what
        // M17 made visible: a card renders "Soundpost heard …" only when it has no
        // note, so the fifth sample deliberately has none. Without that, a screenshot
        // build would show none of this milestone at all and would misrepresent the
        // app — the labels are the differentiator, and hiding them in the demo is the
        // same mistake M17 exists to fix, one layer out.
        //
        // A `nil` note is what the card treats as a silence for the guess to fill;
        // the phrases themselves are looked up at render time, so these stay correct
        // in every language.
        // `yearsAgo` rather than more `daysAgo`, and it matters: M19 §4D's almanac
        // matches the **same calendar day** in an earlier year, so a sample placed
        // with `-365 * 86_400` would land on the wrong day whenever a leap day fell in
        // between and the strip would be missing from a screenshot for reasons nobody
        // would find. The demo library has to be built by the same rule the feature
        // is.
        //
        // **A fixed time of day for each** (M23 §4G), not "now minus whole days": the
        // 2026-09-16 store set was captured at 1:36 AM, so every card in it read
        // "1:33 AM" — a library recorded at night, in a store page, because of when a
        // script happened to run. `at` is the time each sample was "recorded" on its day.
        let samples: [(mood: Mood, note: String?, place: String?, duration: Double,
                       daysAgo: Int, yearsAgo: Int, at: (hour: Int, minute: Int), sounds: [String],
                       shape: (Int) -> Double)] = [
            (.calm, String(localized: "Rain on the glass this morning"), String(localized: "Home"),
             12, 0, 0, (7, 48), ["rain", "raindrop"], rain),
            (.joyful, String(localized: "Kids laughing at the park"), String(localized: "Ueno Park"),
             8, 1, 0, (16, 5), ["laughter", "chatter"], laughter),
            (.nostalgic, String(localized: "The old train crossing bell"), nil,
             17, 3, 0, (18, 32), ["train"], bell),
            (.tender, String(localized: "Her humming in the kitchen"), String(localized: "Home"),
             22, 6, 0, (12, 10), ["water_tap_faucet"], humming),
            // No note: the one card that shows what Soundpost heard.
            (.calm, nil, String(localized: "Home"), 9, 8, 0, (8, 55), ["bird_chirp_tweet", "wind_rustling_leaves"], birds),
            // **On this day, last year** (M19 §4D). No note, so the almanac card
            // shows what Soundpost heard — which is the whole point of a strip
            // called "what this day sounded like".
            (.nostalgic, nil, String(localized: "Kamakura"), 15, 0, 1, (10, 20),
             ["sea_waves", "wind"], waves),
            // Three more, added for the store screenshots and honest about why: a
            // search that matches only two capsules leaves the storage footer inside
            // the viewport, and that footer reads "Capsules live only on this device"
            // in a build with no iCloud account — true of the screenshot rig, false of
            // the app the listing describes. More library pushes it below the fold.
            //
            // Forcing the footer to say something else would have been the easier fix
            // and the wrong one: §4A rule 3 is that a screenshot may only show states
            // the app actually produces, never one assembled for the photograph. Adding
            // demo capsules adds demo data; it does not fabricate a state.
            //
            // They also carry `wind` so a search for it returns four capsules rather
            // than one, which is what makes the search screen worth photographing.
            (.calm, nil, String(localized: "Kamakura"), 11, 2, 0, (15, 40),
             ["wind", "sea_waves"], waves),
            (.melancholy, String(localized: "The wind through the pines"), String(localized: "Ueno Park"),
             19, 4, 0, (13, 15), ["wind_rustling_leaves", "bird_chirp_tweet"], wind),
            (.calm, nil, String(localized: "Home"), 7, 5, 0, (11, 5),
             ["wind", "rain"], wind),
        ]
        let calendar = Calendar.current
        /// `hour:minute` on `day` — but never after `now`, minus `margin`: seeded before
        /// 07:48, "this morning's rain" would otherwise be a recording from the future,
        /// a state the app cannot produce. `screenshots.sh` captures only after 09:30.
        func at(_ hour: Int, _ minute: Int, on day: Date, margin: TimeInterval) -> Date {
            let fixed = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
            return min(fixed, now.addingTimeInterval(-margin))
        }
        for (index, sample) in samples.enumerated() {
            let sameDayEarlierYear = calendar.date(byAdding: .year, value: -sample.yearsAgo, to: now) ?? now
            let day = calendar.date(byAdding: .day, value: -sample.daysAgo, to: sameDayEarlierYear) ?? sameDayEarlierYear
            let capsule = Capsule(createdAt: at(sample.at.hour, sample.at.minute, on: day, margin: 120))
            capsule.audioFileName = "sample\(index).m4a"
            capsule.durationSeconds = sample.duration
            capsule.waveformSamples = (0..<56).map { Float(sample.shape($0)) }
            capsule.mood = sample.mood
            capsule.note = sample.note
            // Descending confidences, so the order on screen is the order here.
            capsule.soundprintRaw = Soundprint(
                classifier: "version1",
                labels: sample.sounds.enumerated().map {
                    Soundprint.Label(identifier: $1, confidence: 0.88 - Double($0) * 0.15)
                }
            ).stored
            if let place = sample.place {
                capsule.place = Place(latitude: 35.7148, longitude: 139.7753, name: place)
            }
            try? capsule.transition(to: .recording)
            try? capsule.transition(to: .captured)
            if index == 1 {
                // One capsule with a pending echo so the bell badge shows in demos.
                capsule.echoAt = now.addingTimeInterval(9 * 86_400)
            }
            context.insert(capsule)
        }

        // A sealed capsule so the locked card/detail state is visible in demos.
        // Newest so it sorts to the top of the gallery for screenshots: 09:12, or a
        // minute ago, whichever is earlier (the samples above stay two minutes back).
        let sealed = Capsule(createdAt: at(9, 12, on: now, margin: 60))
        sealed.audioFileName = "sample_sealed.m4a"
        sealed.durationSeconds = 14
        sealed.waveformSamples = (0..<56).map { i in Float(0.3 + 0.5 * abs(sin(Double(i) * 0.7))) }
        sealed.mood = .energized
        sealed.note = String(localized: "A note to open on my birthday")
        // Carried so the demo also covers the rule that matters most: a sealed-not-due
        // capsule shows NOTHING, note or sound, however much it holds (M17 §4A).
        sealed.soundprintRaw = Soundprint(
            classifier: "version1",
            labels: [Soundprint.Label(identifier: "crowd", confidence: 0.83)]
        ).stored
        try? sealed.transition(to: .recording)
        try? sealed.transition(to: .captured)
        sealed.sealUntil = now.addingTimeInterval(200 * 86_400)
        sealed.sealTimeZoneID = TimeZone.current.identifier
        try? sealed.transition(to: .sealed)
        context.insert(sealed)

        try? context.save()
    }
}
#endif
