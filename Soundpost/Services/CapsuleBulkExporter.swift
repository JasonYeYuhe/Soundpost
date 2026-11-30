import Foundation
import SwiftData

/// One entry per capsule in the bulk export manifest — the user's own data, in a
/// portable, self-describing form (M12 §S7/§4E).
struct ExportManifestEntry: Codable, Equatable {
    let id: String
    let createdAt: Date
    let durationSeconds: Double
    let state: String
    let mood: String?
    let note: String?
    let place: String?
    let sealUntil: Date?
    let echoAt: Date?
    /// What Soundpost's on-device classifier heard, as display phrases.
    ///
    /// Derived personal data: inferred from the user's own recording and synced to
    /// their iCloud with it. An export that omitted it would hand back less than the
    /// app holds — the Settings copy enumerates what is included, so this was
    /// incomplete rather than untrue, but incomplete is not the promise either.
    /// `nil` = never analysed; `[]` = analysed with nothing confident to say, which
    /// is a distinction worth preserving in someone's own copy of their data.
    let soundsHeard: [String]?
    /// The `.m4a` filename in the bundle, or nil if the capsule had no audio.
    let audioFile: String?
}

struct ExportManifest: Codable, Equatable {
    let app: String
    let formatVersion: Int
    let capsuleCount: Int
    let capsules: [ExportManifestEntry]
}

/// **Export-your-data**: a streaming bundle of every capsule as a per-clip `.m4a`
/// plus a `manifest.json` of its metadata, zipped for the system share sheet
/// (M12 §S7/§4E). Nothing new leaves the device — it's the user's own data.
///
/// **P1 (§4E): streaming, NOT a loop around `CapsuleExporter`** (which faults the
/// whole `audioData` blob and is `@MainActor`). Audio is written **one capsule at a
/// time** via a *fresh* `ModelContext` per clip, so each blob is released before the
/// next is loaded — peak memory is one clip, not the whole library. The manifest is
/// built from a metadata-only snapshot pass that never faults audio (the M9
/// gallery-memory rule). Total size is preflighted from clip durations so the UI can
/// warn first.
///
/// **Off the main thread (M24 S2).** This was a `@ModelActor`, on the belief that a
/// model actor is a background thread. Here it is not: M24 §2 measured a model
/// actor's methods running on the main thread, so a whole-library export (every clip
/// read and written, then the zip) held the main thread from start to finish and
/// Settings froze for as long as it took. `export` is now `@concurrent`, so it runs on
/// the global concurrent executor and makes its own `ModelContext` there. That
/// context is created, used and dropped inside one synchronous call (`build`), so it
/// never moves between threads, which is the rule a `ModelContext` asks for, kept
/// without an actor. `@concurrent` is written out rather than left to a plain
/// `nonisolated async`, which runs on the caller's actor (the main one) once
/// `NonisolatedNonsendingByDefault` is on.
struct CapsuleBulkExporter: Sendable {
    let modelContainer: ModelContainer

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    /// Lightweight metadata for the manifest + audio refetch — no `audioData`.
    private struct Snapshot {
        let id: UUID
        let createdAt: Date
        let durationSeconds: Double
        let state: CapsuleState
        let mood: Mood?
        let note: String?
        let placeName: String?
        let sealUntil: Date?
        let echoAt: Date?
        let audioFileName: String?
        let soundprintRaw: String?
    }

    /// Estimate the export's audio size from clip durations alone (the gallery's
    /// ~8 KB/s estimate — never reads file sizes or faults blobs), so the UI can
    /// warn before a large export. Synchronous and context-taking so the view can
    /// call it on the main context.
    static func estimatedBytes(in context: ModelContext) -> Int64 {
        let rows = (try? context.fetch(FetchDescriptor<Capsule>())) ?? []
        return rows.reduce(Int64(0)) { $0 + Int64($1.durationSeconds * 8_000) }
    }

    /// Build the export bundle and zip it; returns the `.zip` URL for the share
    /// sheet. Runs off the main thread, on a context of its own (see the type).
    ///
    /// Everything is written inside `workspace` (M20 §4C), which the caller cleans
    /// when the share sheet is done and the launch scavenge reclaims after a crash.
    /// The uncompressed folder goes as soon as the zip exists — it is a second copy
    /// of every clip, and nothing shares it. A failure cleans the whole workspace.
    @concurrent
    func export(in workspace: VideoExportWorkspace? = nil,
                audioStore: AudioStore = AudioStore(),
                listening: Bool = SoundAnalysisPreferences.mayReveal) async throws -> URL {
        try Self.build(from: modelContainer, in: workspace,
                       audioStore: audioStore, listening: listening)
    }

    /// All of `export`, synchronously: no suspension point, so the context made here
    /// stays on the one thread that made it.
    private static func build(from container: ModelContainer,
                              in workspace: VideoExportWorkspace?,
                              audioStore: AudioStore,
                              listening: Bool) throws -> URL {
        #if DEBUG
        exportThreadForTesting?(pthread_main_np() != 0)
        #endif
        let base = try workspace
            ?? VideoExportWorkspace.makeUnique(named: VideoExportWorkspace.dataExportContainerName)
        do {
            return try buildZip(in: base.directory, container: container,
                                audioStore: audioStore, listening: listening)
        } catch {
            base.clean()
            throw error
        }
    }

    private static func buildZip(in base: URL, container: ModelContainer,
                                 audioStore: AudioStore, listening: Bool) throws -> URL {
        let folder = base.appending(path: "Soundpost", directoryHint: .isDirectory)
        let context = ModelContext(container)
        // **One fetch for the whole export**, on the export's own context (M18 §4B).
        // The export covers the entire library, so the whole table is the scope; a
        // per-capsule read here would be one fetch per clip inside the streaming loop
        // the type exists to keep cheap.
        let rejecting = try SoundRejectionStore.index(in: context)
        try writeBundle(in: context, container: container, to: folder,
                        audioStore: audioStore, listening: listening,
                        rejecting: rejecting)
        let zipURL = base.appending(path: "Soundpost.zip", directoryHint: .notDirectory)
        try zip(folder: folder, to: zipURL)
        try? FileManager.default.removeItem(at: folder)
        return zipURL
    }

    /// The streaming bundle core, synchronous so it can be unit-tested against any
    /// context and container. `export` calls it off the main thread, on its own context.
    /// - Parameter listening: whether the account currently permits Soundpost to
    ///   listen. Threaded as a defaulted parameter, the same seam
    ///   `GalleryFilter.apply` and every other M15 gate uses, rather than read down
    ///   in the loop — this type is `nonisolated` and testable precisely because its
    ///   decisions arrive as arguments.
    static func writeBundle(
        in context: ModelContext,
        container: ModelContainer,
        to folder: URL,
        audioStore: AudioStore = AudioStore(),
        listening: Bool = SoundAnalysisPreferences.mayReveal,
        rejecting: RejectionIndex,
        fileManager: FileManager = .default
    ) throws {
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)

        // Pass 1 — metadata-only snapshot (no audio faulted).
        let rows = try context.fetch(
            FetchDescriptor<Capsule>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        )
        let snapshots = rows.map { capsule in
            Snapshot(
                id: capsule.id,
                createdAt: capsule.createdAt,
                durationSeconds: capsule.durationSeconds,
                state: capsule.state,
                mood: capsule.mood,
                note: capsule.note,
                placeName: capsule.place?.name,
                sealUntil: capsule.sealUntil,
                echoAt: capsule.echoAt,
                audioFileName: capsule.audioFileName,
                soundprintRaw: capsule.soundprintRaw
            )
        }

        // Pass 2 — write each clip via a FRESH context so its blob is released
        // before the next is loaded (the §4E streaming guarantee).
        var entries: [ExportManifestEntry] = []
        var usedNames = Set<String>()
        for snap in snapshots {
            let audioName = Self.audioFileName(for: snap, taken: &usedNames)
            let wrote = autoreleasepool { () -> Bool in
                let scratch = ModelContext(container)
                let id = snap.id
                var descriptor = FetchDescriptor<Capsule>(predicate: #Predicate { $0.id == id })
                descriptor.fetchLimit = 1
                guard let capsule = try? scratch.fetch(descriptor).first else { return false }
                let dest = folder.appending(path: audioName, directoryHint: .notDirectory)
                if let data = capsule.audioData {
                    return (try? data.write(to: dest, options: .atomic)) != nil
                }
                if let file = snap.audioFileName, audioStore.fileExists(file) {
                    return (try? fileManager.copyItem(at: audioStore.url(for: file), to: dest)) != nil
                }
                return false
            }
            entries.append(ExportManifestEntry(
                id: snap.id.uuidString,
                createdAt: snap.createdAt,
                durationSeconds: snap.durationSeconds,
                state: snap.state.rawValue,
                mood: snap.mood?.rawValue,
                note: snap.note,
                place: snap.placeName,
                sealUntil: snap.sealUntil,
                echoAt: snap.echoAt,
                // Display phrases, not raw classifier identifiers: the export is for
                // the person, and "a waterfall" is their data in a form they can read
                // where `waterfall=0.62` is ours.
                //
                // **Consent-gated (M17 §4D).** This read `snap.soundprintRaw`
                // unconditionally, with no reference to `SoundAnalysisPreferences`
                // anywhere in the file, while search has threaded `listening:` since
                // M15 for exactly the case the app ships user-facing copy about: an
                // erase that lags or fails. An export taken in that window wrote the
                // sounds Soundpost heard for someone who had turned listening off,
                // into a file they keep. `nil` rather than `[]`, because "we are not
                // telling you what we heard" is not "we heard nothing" — and it is the
                // value the row itself will hold once the erase catches up.
                // Corrections apply here too (M18 §4C). An export is the copy of
                // their data someone keeps, so writing back a label they had told the
                // app was wrong would preserve the assertion in the one place the app
                // can never take it back from.
                soundsHeard: listening
                    ? Soundprint(stored: snap.soundprintRaw)?
                        .showablePhrases(rejecting: rejecting.sounds(for: snap.id))
                    : nil,
                audioFile: wrote ? audioName : nil
            ))
        }

        let manifest = ExportManifest(
            app: "Soundpost",
            formatVersion: 1,
            capsuleCount: entries.count,
            capsules: entries
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(manifest)
        try data.write(to: folder.appending(path: "manifest.json", directoryHint: .notDirectory), options: .atomic)
    }

    /// A readable, collision-free clip filename: `yyyy-MM-dd-<uuid8>.m4a`.
    private static func audioFileName(for snap: Snapshot, taken: inout Set<String>) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let stamp = formatter.string(from: snap.createdAt)
        let short = snap.id.uuidString.prefix(8)
        var name = "\(stamp)-\(short).m4a"
        var n = 2
        while taken.contains(name) { name = "\(stamp)-\(short)-\(n).m4a"; n += 1 }
        taken.insert(name)
        return name
    }

    /// Zip a directory using `NSFileCoordinator`'s `.forUploading` intent — the
    /// first-party way to produce a `.zip` of a folder with zero dependencies.
    static func zip(folder: URL, to destination: URL, fileManager: FileManager = .default) throws {
        let coordinator = NSFileCoordinator()
        var coordError: NSError?
        var thrown: Error?
        coordinator.coordinate(readingItemAt: folder, options: [.forUploading], error: &coordError) { tempZip in
            do {
                if fileManager.fileExists(atPath: destination.path) {
                    try fileManager.removeItem(at: destination)
                }
                try fileManager.copyItem(at: tempZip, to: destination)
            } catch {
                thrown = error
            }
        }
        if let coordError { throw coordError }
        if let thrown { throw thrown }
    }
}

#if DEBUG
extension CapsuleBulkExporter {
    /// Test seam (M24 S2): told, once per export, whether the export's work is running
    /// on the main thread. A task-local, so a test sees only its own export.
    @TaskLocal static var exportThreadForTesting: (@Sendable (Bool) -> Void)?
}
#endif
