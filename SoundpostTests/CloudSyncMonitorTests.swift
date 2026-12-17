import Testing
import Foundation
import CloudKit
import CoreData
@testable import Soundpost

/// M9 §S5: CloudKit edge cases are surfaced as a calm state, never as a "broken"
/// error. Signed-out and over-quota become quiet notes; every other sync error
/// is logged, not shown. The local app keeps working regardless.
@MainActor
struct CloudSyncMonitorTests {

    @Test func signedOutIsSurfaced() {
        #expect(CloudSyncMonitor.surfacedState(for: CKError(.notAuthenticated)) == .signedOut)
    }

    @Test func quotaExceededIsSurfaced() {
        #expect(CloudSyncMonitor.surfacedState(for: CKError(.quotaExceeded)) == .quotaExceeded)
    }

    @Test func transientAndForeignErrorsAreNotSurfaced() {
        #expect(CloudSyncMonitor.surfacedState(for: CKError(.networkUnavailable)) == nil)
        #expect(CloudSyncMonitor.surfacedState(for: CKError(.serviceUnavailable)) == nil)
        #expect(CloudSyncMonitor.surfacedState(for: NSError(domain: "x", code: 7)) == nil)
    }

    /// CoreData+CloudKit reports a missing iCloud account as Cocoa error 134400,
    /// NOT a bare CKError — observed on a CloudKit-entitled simulator build with
    /// no signed-in account. This must still read as signed out.
    @Test func cocoaNoAccountErrorSurfacesSignedOut() {
        let error = NSError(domain: NSCocoaErrorDomain, code: 134400,
                            userInfo: [NSLocalizedFailureReasonErrorKey: "Unable to initialize without an iCloud account"])
        #expect(CloudSyncMonitor.surfacedState(for: error) == .signedOut)
    }

    /// A CKError that CoreData wrapped under NSUnderlyingError is still found.
    @Test func wrappedCKErrorIsUnwrapped() {
        let inner = CKError(.notAuthenticated)
        let outer = NSError(domain: NSCocoaErrorDomain, code: 134060,
                            userInfo: [NSUnderlyingErrorKey: inner])
        #expect(CloudSyncMonitor.surfacedState(for: outer) == .signedOut)
    }

    @Test func applyTracksSyncLifecycle() {
        let monitor = CloudSyncMonitor()
        #expect(monitor.state == .unknown)

        monitor.apply(error: nil, finished: false)
        #expect(monitor.state == .syncing)

        monitor.apply(error: nil, finished: true)
        #expect(monitor.state == .ok)

        monitor.apply(error: CKError(.notAuthenticated), finished: true)
        #expect(monitor.state == .signedOut)

        monitor.apply(error: CKError(.quotaExceeded), finished: true)
        #expect(monitor.state == .quotaExceeded)
    }

    /// A transient, non-surfaced error must not clobber a known state — honest
    /// copy shouldn't flicker on a network blip.
    @Test func transientErrorPreservesPriorState() {
        let monitor = CloudSyncMonitor()
        monitor.apply(error: CKError(.quotaExceeded), finished: true)
        monitor.apply(error: CKError(.networkUnavailable), finished: true)
        #expect(monitor.state == .quotaExceeded)
    }

    /// The one that matters: on a phone with no iCloud account CoreData says so once, tens
    /// of milliseconds after the store opens, and every launch before 1.14.1 missed it and
    /// read "Backed up to your iCloud" (M25 S6). So the monitor must be listening by the time
    /// the store starts to open. A real CloudKit store here was tried and dropped: in the full
    /// suite its setup sometimes never reported at all (M25 §13).
    @Test func theMonitorListensBeforeTheStoreOpens() {
        let center = RecordingCenter()
        _ = CloudSyncMonitor().opening(center: center) {
            #expect(center.observed == [NSPersistentCloudKitContainer.eventChangedNotification])
            return ProductionStore(container: TestSupport.container, rung: .cloudKit)
        }
    }

    private final class RecordingCenter: NotificationCenter, @unchecked Sendable {
        var observed: [Notification.Name?] = []
        override func addObserver(forName name: Notification.Name?, object obj: Any?, queue: OperationQueue?,
                                  using block: @escaping @Sendable (Notification) -> Void) -> NSObjectProtocol {
            observed.append(name)
            return super.addObserver(forName: name, object: obj, queue: queue, using: block)
        }
    }

    /// The app opens its store that way: `opening` is the only door to a rung.
    @Test func theAppOpensItsStoreThroughTheMonitor() throws {
        let url = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Soundpost/SoundpostApp.swift")
        #expect(try String(contentsOf: url, encoding: .utf8)
            .contains("syncMonitor.opening { SoundpostModelContainer.makeProductionContainer() }"))
    }

    // MARK: backup (rung + state -> user-facing copy)

    private func monitor(rung: StorageRung, state error: Error? = nil, finished: Bool = true) -> CloudSyncMonitor {
        let m = CloudSyncMonitor()
        _ = m.opening(center: NotificationCenter()) {
            ProductionStore(container: TestSupport.container, rung: rung)
        }
        if let error { m.apply(error: error, finished: finished) }
        return m
    }

    @Test func localRungIsAlwaysLocalOnly() {
        // No CloudKit configured — never claim iCloud backup, regardless of state.
        #expect(monitor(rung: .local).backup == .localOnly)
        #expect(monitor(rung: .inMemory).backup == .localOnly)
    }

    @Test func cloudKitRungAssumesBackedUpUntilProvenOtherwise() {
        // Fresh (.unknown) and healthy (.ok) both read as backed up.
        #expect(monitor(rung: .cloudKit).backup == .iCloud)
        #expect(monitor(rung: .cloudKit, state: nil).backup == .iCloud)
    }

    @Test func cloudKitRungReflectsSignedOutAndQuota() {
        #expect(monitor(rung: .cloudKit, state: CKError(.notAuthenticated)).backup == .signedOut)
        #expect(monitor(rung: .cloudKit, state: CKError(.quotaExceeded)).backup == .quotaFull)
    }
}

/// One report per kind of sync error per launch, as integers (M20 §4D).
@MainActor
@Suite("Sync errors reach Sentry once, as numbers")
struct CloudSyncErrorReportTests {
    private func wrapped(_ ck: CKError.Code, inCocoa code: Int = 134_421) -> NSError {
        NSError(domain: NSCocoaErrorDomain, code: code,
                userInfo: [NSUnderlyingErrorKey: CKError(ck)])
    }

    @Test func aRetryStormIsReportedOnce() {
        let monitor = CloudSyncMonitor()
        var sent: [CloudSyncMonitor.ErrorReport] = []
        monitor.sendReport = { sent.append($0) }

        // Not network errors: since M21 an offline phone is logged, not reported
        // (`HonestAndQuietTests.anOfflinePhoneIsLoggedNotReported`).
        for _ in 0..<98 { monitor.apply(error: wrapped(.zoneBusy), finished: true) }
        monitor.apply(error: wrapped(.serverRejectedRequest), finished: true)
        monitor.apply(error: CKError(.zoneBusy), finished: true)

        #expect(sent.count == 3, "one per (domain, code, CloudKit code), not one per event")
    }

    @Test func theReportCarriesTheDomainAndTheCloudKitCodeBeneath() {
        let report = CloudSyncMonitor.report(for: wrapped(.serverRejectedRequest))
        #expect(report.domain == CloudSyncMonitor.Domain.cocoa.rawValue)
        #expect(report.code == 134_421)
        #expect(report.cloudKitCode == CKError.Code.serverRejectedRequest.rawValue)

        let bare = CloudSyncMonitor.report(for: NSError(domain: "com.example.Other", code: 7))
        #expect(bare.domain == CloudSyncMonitor.Domain.other.rawValue)
        #expect(bare.cloudKitCode == -1)
    }

    @Test func surfacedErrorsAreNotReported() {
        let monitor = CloudSyncMonitor()
        var sent: [CloudSyncMonitor.ErrorReport] = []
        monitor.sendReport = { sent.append($0) }
        monitor.apply(error: CKError(.quotaExceeded), finished: true)
        #expect(sent.isEmpty)
    }
}
