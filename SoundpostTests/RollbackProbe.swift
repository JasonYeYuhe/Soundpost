import Foundation
import SQLite3
import SwiftData
import Testing
@testable import Soundpost

/// Throwaway. What brings a pending delete back, per OS, after a save that really failed
/// (a trigger refuses the row) and after one that was never tried.
@MainActor
@Suite(.serialized)
struct RollbackProbe {
    enum Recovery: String, CaseIterable {
        case rollback, processThenRollback, rollbackTwice, insert, rollbackThenInsert, insertThenRollback, undo
    }

    @Test(arguments: Recovery.allCases, [false, true])
    func probe(_ recovery: Recovery, realFailure: Bool) throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "Probe-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appending(path: "s.store")
        let container = try ModelContainer(
            for: SoundpostModelContainer.productionSchema,
            configurations: ModelConfiguration(url: url, cloudKitDatabase: .none))
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let store = CapsuleStore(context: context)

        let capsule = Capsule()
        context.insert(capsule)
        try SoundRejectionStore.set(true, identifier: "rain", forCapsule: capsule.id, in: context)
        try context.save()
        if recovery == .undo { context.undoManager = UndoManager() }
        let rows = try context.fetch(FetchDescriptor<SoundRejection>())

        try store.delete(capsule)
        var failure = "not tried"
        if realFailure {
            var db: OpaquePointer?
            #expect(sqlite3_open(url.path, &db) == SQLITE_OK)
            #expect(sqlite3_exec(db, "CREATE TRIGGER no BEFORE DELETE ON ZCAPSULE BEGIN SELECT RAISE(ABORT, 'no'); END", nil, nil, nil) == SQLITE_OK)
            do { try context.save(); failure = "SAVED" } catch { failure = "threw \((error as NSError).domain) \((error as NSError).code)" }
            #expect(sqlite3_exec(db, "DROP TRIGGER no", nil, nil, nil) == SQLITE_OK)
            sqlite3_close(db)
        }

        switch recovery {
        case .rollback: context.rollback()
        case .processThenRollback: context.processPendingChanges(); context.rollback()
        case .rollbackTwice: context.rollback(); context.rollback()
        case .insert: context.insert(capsule); rows.forEach { context.insert($0) }
        case .rollbackThenInsert: context.rollback(); context.insert(capsule); rows.forEach { context.insert($0) }
        case .insertThenRollback: context.insert(capsule); rows.forEach { context.insert($0) }; context.rollback()
        case .undo: context.undoManager?.undo()
        }

        func counts(_ c: ModelContext) -> String {
            let a = (try? c.fetchCount(FetchDescriptor<Capsule>())) ?? -1
            let b = (try? c.fetchCount(FetchDescriptor<SoundRejection>())) ?? -1
            return "\(a)/\(b)"
        }
        let before = "here \(counts(context)) pendingDeletes \(context.deletedModelsArray.count) isDeleted \(capsule.isDeleted)"
        // The next thing the user does, saved: does the delete land with it?
        context.insert(Capsule())
        var later = "ok"
        do { try context.save() } catch { later = "threw \(error)" }
        let onDisk = counts(ModelContext(container))
        let verdict = onDisk == "2/1" ? "KEPT" : "LOST"
        print("PROBE \(verdict) \(recovery.rawValue) | real failure: \(realFailure) (\(failure)) | \(before) | later save \(later) | on disk \(onDisk), want 2/1")
    }
}
