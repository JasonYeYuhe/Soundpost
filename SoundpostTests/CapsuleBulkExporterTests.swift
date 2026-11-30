import Testing
import Foundation
import SwiftData
@testable import Soundpost

/// Bulk export-your-data (§S7/§4E): a streaming per-capsule `.m4a` bundle + a
/// metadata manifest, built one clip at a time (never faulting all audio at once).
@Suite(.serialized)
@MainActor
struct CapsuleBulkExporterTests {

    private func seed(_ store: CapsuleStore, note: String, mood: Mood, blobByte: UInt8, bytes: Int) throws -> Capsule {
        let c = store.create()
        try store.markRecording(c)
        try store.markCaptured(c, audioFileName: "f.m4a", audioData: Data(repeating: blobByte, count: bytes),
                               durationSeconds: 6, waveformSamples: [0.3])
        c.note = note; c.mood = mood
        try store.save()
        return c
    }

    private func tempFolder() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "bulk-test-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    @Test func bundleHasPerCapsuleAudioAndAManifest() throws {
        let store = try TestSupport.freshStore()
        let a = try seed(store, note: "rain", mood: .calm, blobByte: 0xA1, bytes: 4000)
        let b = try seed(store, note: "birds", mood: .joyful, blobByte: 0xB2, bytes: 5000)
        let folder = tempFolder()
        // Remove the bundle folder itself — NOT its parent. `tempFolder()` is a
        // direct child of the app's temporary directory, so deleting the parent
        // recursively wipes `tmp/` out from under every other test that has a
        // file there (found by M13 S0, the first test to hold temp files across
        // an `await`: its source `.m4a` vanished mid-render).
        defer { try? FileManager.default.removeItem(at: folder) }

        try CapsuleBulkExporter.writeBundle(in: store.context, container: TestSupport.container, to: folder, rejecting: .none)

        // Manifest decodes and describes both capsules.
        let manifestURL = folder.appending(path: "manifest.json")
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let manifest = try decoder.decode(ExportManifest.self, from: Data(contentsOf: manifestURL))
        #expect(manifest.capsuleCount == 2)
        #expect(Set(manifest.capsules.map(\.note)) == ["rain", "birds"])
        #expect(Set(manifest.capsules.compactMap(\.mood)) == [Mood.calm.rawValue, Mood.joyful.rawValue])

        // Each clip is written and its bytes match that capsule's blob exactly —
        // proving the per-capsule streaming read produced correct, distinct audio.
        for (capsule, byte, count) in [(a, UInt8(0xA1), 4000), (b, UInt8(0xB2), 5000)] {
            let entry = try #require(manifest.capsules.first { $0.id == capsule.id.uuidString })
            let file = try #require(entry.audioFile)
            let data = try Data(contentsOf: folder.appending(path: file))
            #expect(data == Data(repeating: byte, count: count))
        }
    }

    @Test func capsuleWithoutAudioHasNilEntryAndNoFile() throws {
        let store = try TestSupport.freshStore()
        let c = store.create()
        try store.markRecording(c)
        // Captured with no audioData and a file that doesn't exist on disk.
        try store.markCaptured(c, audioFileName: "missing.m4a", audioData: nil, durationSeconds: 3, waveformSamples: [])
        try store.save()
        let folder = tempFolder()
        // Remove the bundle folder itself — NOT its parent. `tempFolder()` is a
        // direct child of the app's temporary directory, so deleting the parent
        // recursively wipes `tmp/` out from under every other test that has a
        // file there (found by M13 S0, the first test to hold temp files across
        // an `await`: its source `.m4a` vanished mid-render).
        defer { try? FileManager.default.removeItem(at: folder) }

        try CapsuleBulkExporter.writeBundle(in: store.context, container: TestSupport.container, to: folder, rejecting: .none)

        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let manifest = try decoder.decode(ExportManifest.self, from: Data(contentsOf: folder.appending(path: "manifest.json")))
        #expect(manifest.capsuleCount == 1)
        #expect(manifest.capsules.first?.audioFile == nil)
        // No stray .m4a written.
        let contents = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(!contents.contains { $0.hasSuffix(".m4a") })
    }

    @Test func estimatedBytesSumsFromDurations() throws {
        let store = try TestSupport.freshStore()
        _ = try seed(store, note: "a", mood: .calm, blobByte: 1, bytes: 100)     // duration 6s
        _ = try seed(store, note: "b", mood: .tender, blobByte: 2, bytes: 100)   // duration 6s
        // 2 × 6s × 8000 B/s = 96_000.
        #expect(CapsuleBulkExporter.estimatedBytes(in: store.context) == 96_000)
    }

    @Test func exportProducesANonEmptyZip() async throws {
        // Its own container, and the exporter reads that one rather than the shared
        // singleton: an `async` test on the store every other suite resets can have
        // its capsule deleted mid-`await`, which reads as "the export was empty".
        let store = try TestSupport.isolatedStore()
        _ = try seed(store, note: "zip me", mood: .nostalgic, blobByte: 0xC3, bytes: 3000)
        let exporter = CapsuleBulkExporter(modelContainer: store.context.container)
        let root = FileManager.default.temporaryDirectory
            .appending(path: "BulkExportTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let workspace = try VideoExportWorkspace.makeUnique(
            named: VideoExportWorkspace.dataExportContainerName, inTemporaryDirectory: root)
        let url = try await exporter.export(in: workspace)
        #expect(url.pathExtension == "zip")
        let size = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        #expect(size > 0)
    }

    /// M20 §4C: the export leaves one thing in `tmp` — the zip, inside a workspace the
    /// share sheet cleans and the launch scavenge reclaims. It used to leave the
    /// uncompressed copy of every clip beside the zip, loose in `tmp`, forever.
    @Test func exportLeavesOnlyTheZipAndTheScavengeReclaimsIt() async throws {
        let store = try TestSupport.isolatedStore()
        _ = try seed(store, note: "tidy", mood: .calm, blobByte: 0x11, bytes: 2000)
        let exporter = CapsuleBulkExporter(modelContainer: store.context.container)
        let root = FileManager.default.temporaryDirectory
            .appending(path: "BulkExportTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let workspace = try VideoExportWorkspace.makeUnique(
            named: VideoExportWorkspace.dataExportContainerName, inTemporaryDirectory: root)

        let url = try await exporter.export(in: workspace)

        let left = try FileManager.default.contentsOfDirectory(atPath: workspace.directory.path)
        #expect(left == [url.lastPathComponent], "only the zip may stay behind: \(left)")
        #expect(url.deletingLastPathComponent().standardizedFileURL
                == workspace.directory.standardizedFileURL)
        #expect(VideoExportWorkspace.scavenge(named: VideoExportWorkspace.dataExportContainerName,
                                              inTemporaryDirectory: root) == 1)
        #expect(!FileManager.default.fileExists(atPath: workspace.directory.path))
    }

    /// 1.9.0 and earlier left every export loose in `tmp` as `Soundpost-Export-<UUID>`.
    /// The launch scavenge removes those directories and nothing else in `tmp`.
    @Test func theLaunchScavengeRemovesOnlyOldExportBundles() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory
            .appending(path: "LegacyExportTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? fm.removeItem(at: root) }
        let old = root.appending(path: "Soundpost-Export-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fm.createDirectory(at: old.appending(path: "Soundpost", directoryHint: .isDirectory),
                               withIntermediateDirectories: true)
        try Data([1]).write(to: old.appending(path: "Soundpost.zip"))
        let file = root.appending(path: "Soundpost-Export-notes.txt")
        try Data([2]).write(to: file)
        let other = root.appending(path: "SomethingElse", directoryHint: .isDirectory)
        try fm.createDirectory(at: other, withIntermediateDirectories: true)
        let current = VideoExportWorkspace.container(named: VideoExportWorkspace.dataExportContainerName,
                                                     inTemporaryDirectory: root)
        try fm.createDirectory(at: current, withIntermediateDirectories: true)

        #expect(VideoExportWorkspace.scavengeLegacyDataExports(inTemporaryDirectory: root) == 1)

        #expect(!fm.fileExists(atPath: old.path))
        #expect(fm.fileExists(atPath: file.path), "a file, not an export bundle")
        #expect(fm.fileExists(atPath: other.path))
        #expect(fm.fileExists(atPath: current.path), "this build's own container")
        #expect(fm.fileExists(atPath: root.path), "never the directory it was given")
    }
}

/// M24 S2: the export does its work off the main thread. It was a `@ModelActor`, and a
/// model actor's methods run on the main thread here (M24 §2), so a whole-library export
/// held the main thread until the zip was done and Settings froze for that long.
@MainActor
struct BulkExportRunsOffTheMainThreadTests {
    @Test func theExportRunsOffTheMainThread() async throws {
        let store = try TestSupport.isolatedStore()
        let c = store.create()
        try store.markRecording(c)
        // Random bytes, so the zip cannot shrink the clip below its own size.
        let clip = Data((0..<3000).map { _ in UInt8.random(in: 0...255) })
        try store.markCaptured(c, audioFileName: "f.m4a", audioData: clip,
                               durationSeconds: 6, waveformSamples: [0.3])
        try store.save()
        let exporter = CapsuleBulkExporter(modelContainer: store.context.container)
        let root = FileManager.default.temporaryDirectory
            .appending(path: "BulkExportThreadTest-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let workspace = try VideoExportWorkspace.makeUnique(
            named: VideoExportWorkspace.dataExportContainerName, inTemporaryDirectory: root)

        let seen = ExportThreads()
        let url = try await CapsuleBulkExporter.$exportThreadForTesting.withValue({ seen.append($0) }) {
            try await exporter.export(in: workspace, listening: false)
        }

        #expect(seen.all == [false], "the export's work ran on the main thread: \(seen.all)")
        // And it was the whole export, not an early return: the zip holds the clip. An
        // export of an empty library is a zip of `manifest.json` alone, far smaller.
        let size = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        #expect(url.pathExtension == "zip" && size > clip.count, "zip of \(size) bytes")
    }
}

/// What the export's thread probe reported, from whichever thread reported it.
private final class ExportThreads: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Bool] = []
    func append(_ value: Bool) { lock.withLock { values.append(value) } }
    var all: [Bool] { lock.withLock { values } }
}
