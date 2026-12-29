import Testing
import Foundation
import SwiftData
@testable import Soundpost

/// Which capsules a video can be made of (M13 §4E), and the cardinal rule: **Soundpost
/// never charges you to receive a memory** (§1.1). Receiving, revealing, browsing,
/// playing and exporting your own data stays free, and so does sharing a capsule since
/// M28 S1 (`SharingTests`). These tests exist so that can't quietly regress.
@MainActor
struct VideoGateTests {

    private func captured(audioData: Data? = Data([1, 2, 3]), note: String? = "rain") throws -> Capsule {
        let capsule = Capsule()
        try capsule.transition(to: .recording)
        try capsule.transition(to: .captured)
        capsule.audioData = audioData
        capsule.durationSeconds = 7
        capsule.waveformSamples = [0.2, 0.8, 0.5]
        capsule.note = note
        capsule.mood = .calm
        return capsule
    }

    private let free = ProGate(isPro: false)

    // MARK: - The decision matrix

    @Test func anOpenCapsuleWithASoundMayBeMadeIntoAVideo() {
        #expect(VideoExportPolicy.decide(isContentVisible: true, hasAudio: true) == .allowed)
    }

    @Test func noAudioIsAnHonestRefusal() {
        #expect(VideoExportPolicy.decide(isContentVisible: true, hasAudio: false) == .nothingToExport)
    }

    @Test func hiddenContentIsNeverExportable() {
        #expect(VideoExportPolicy.decide(isContentVisible: false, hasAudio: true) == .nothingToExport)
        #expect(VideoExportPolicy.decide(isContentVisible: false, hasAudio: false) == .nothingToExport)
    }

    // MARK: - Over real capsules

    @Test func aSealedNotDueCapsuleCannotBeVideoExported() throws {
        let capsule = try captured()
        try capsule.transition(to: .sealed)
        capsule.sealUntil = Date(timeIntervalSinceNow: 60 * 60 * 24 * 365)

        #expect(!capsule.isContentVisible())
        #expect(VideoExportPolicy.decide(for: capsule) == .nothingToExport)
    }

    @Test func aSealedCapsuleWhoseDayHasComeCanBeExported() throws {
        let capsule = try captured()
        try capsule.transition(to: .sealed)
        capsule.sealUntil = Date(timeIntervalSinceNow: -60)

        #expect(capsule.isContentVisible())
        #expect(VideoExportPolicy.decide(for: capsule) == .allowed)
    }

    @Test func aCapsuleWithOnlyLegacyOnDiskAudioCanStillBeExported() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "VideoGateTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let audioStore = AudioStore(directory: directory)
        let fileName = try TestSupport.writeSineClip(into: audioStore, seconds: 0.5)

        // Pre-backfill capsule: audio only on disk, no blob.
        let capsule = try captured(audioData: nil)
        capsule.audioFileName = fileName
        #expect(VideoExportPolicy.decide(for: capsule, audioStore: audioStore) == .allowed)

        // …and a dangling filename is refused honestly rather than crashing later.
        capsule.audioFileName = "gone.m4a"
        #expect(VideoExportPolicy.decide(for: capsule, audioStore: audioStore) == .nothingToExport)
    }

    // MARK: - Free features stay free (§1.1, S3 regression tests)

    /// Receiving and revealing a memory never consults the gate. A resurfaced
    /// capsule opens, and its content is visible, with no entitlement at all.
    @Test func revealingAndOpeningAMemoryStaysFree() throws {
        let store = try TestSupport.freshStore()
        let capsule = store.create()
        try store.markRecording(capsule)
        try store.markCaptured(capsule, audioFileName: "clip.m4a", audioData: Data([9]),
                               durationSeconds: 5, waveformSamples: [0.4])
        // Two days back, so `SealClock`'s normalization to 09:00 local can't land it
        // in the future.
        try store.seal(capsule, until: Date(timeIntervalSinceNow: -60 * 60 * 48))
        try store.save()

        #expect(capsule.isDueToResurface())
        try store.markResurfaced(capsule)
        #expect(capsule.isContentVisible())
        try store.open(capsule)
        try store.save()

        // Visibility is a function of state and date — the gate is not an input.
        #expect(capsule.isContentVisible())
        #expect(free.maxRecordingDuration == 60)   // still not Pro, and it changed nothing
    }

    @Test func playbackStaysFree() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "VideoGateTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let audioStore = AudioStore(directory: directory)
        let fileName = try TestSupport.writeSineClip(into: audioStore, seconds: 0.5)

        let capsule = try captured(audioData: try Data(contentsOf: audioStore.url(for: fileName)))
        let player = AudioPlayer(store: audioStore)
        try player.play(capsule)
        #expect(player.state != .idle)
        player.stop()
    }

    @Test func browsingAndSearchStayFree() throws {
        let rain = try captured(note: "rain on the window")
        let birds = try captured(note: "birds at dawn")
        birds.mood = .joyful

        let all = [rain, birds]
        #expect(GalleryFilter.apply(all, .init(searchText: "rain"), rejecting: .none).count == 1)
        #expect(GalleryFilter.apply(all, .init(moods: [.joyful]), rejecting: .none).count == 1)
        #expect(GalleryFilter.apply(all, .init(), rejecting: .none).count == 2)
    }

    /// Export-your-data is a portability right, not a Pro feature — it must keep
    /// working for a free user.
    @Test func exportingYourOwnDataStaysFree() throws {
        let store = try TestSupport.freshStore()
        let capsule = store.create()
        try store.markRecording(capsule)
        try store.markCaptured(capsule, audioFileName: "clip.m4a", audioData: Data(repeating: 7, count: 128),
                               durationSeconds: 4, waveformSamples: [0.5])
        capsule.note = "mine to keep"
        try store.save()

        let folder = FileManager.default.temporaryDirectory
            .appending(path: "VideoGateTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }

        try CapsuleBulkExporter.writeBundle(
            in: store.context,
            container: TestSupport.container,
            to: folder,
            rejecting: .none
        )
        let manifest = try JSONDecoder.iso8601.decode(
            ExportManifest.self,
            from: Data(contentsOf: folder.appending(path: "manifest.json"))
        )
        #expect(manifest.capsuleCount == 1)
        #expect(manifest.capsules.first?.audioFile != nil)
    }
}

private extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
