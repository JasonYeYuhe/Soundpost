import AppIntents
import SwiftUI
import SwiftData
import UIKit

/// The calm Settings hub (M12 §S7/§4E): privacy/support, notification + iCloud
/// state, the personalized-notifications toggle, the restore outcome, "Delete my
/// cloud data" (moved here from the gallery footer), and bulk export-your-data.
/// Secondary chrome — not an engagement surface.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(CloudSyncMonitor.self) private var syncMonitor
    @Environment(DeliveryRegistrar.self) private var registrar
    @Environment(NotificationCoordinator.self) private var notifications
    @Environment(StoreService.self) private var store

    @AppStorage(NotificationPreferences.personalizedKey) private var personalizedNotifications = false
    @AppStorage(DeliveryPreferences.optedOutKey) private var cloudOptedOut = false
    /// Consent for on-device listening (M15 §4I). Default on — see
    /// `SoundAnalysisPreferences` for why this one is not opt-in.
    ///
    /// Read-only here: the switch writes through `listeningBinding`, which records
    /// the account-wide answer FIRST and only moves this mirror if that write lands.
    /// `ListeningConsentStore.applyToDevice` refreshes it at launch and on every
    /// remote merge, so a change made on another device shows up here.
    // `store:` is `SoundAnalysisPreferences.defaults`, not the implicit
    // `UserDefaults.standard`. The rule these two compose — `mayReveal` — is read two
    // ways in this app: through `SoundAnalysisPreferences`, which honours the
    // task-local test suite and the screenshot build's own suite, and through
    // `@AppStorage`, which until now went straight to `.standard` and honoured
    // neither. The two disagreed the moment either seam was used: the screenshot
    // build's gallery card named a sound and its detail screen, one tap away, showed
    // none (M19 §4A). One source of truth, or it is not a rule.
    @AppStorage(SoundAnalysisPreferences.enabledKey,
                store: SoundAnalysisPreferences.defaults) private var listeningEnabled = true

    /// Only to know whether there is a choice to undo — see `personalisationOnlySection`.
    /// Observed rather than read from `UserDefaults` in `body`, so a reset made inside
    /// "Make it yours" updates this screen on the way back.
    @AppStorage(MoodPalette.storageKey) private var moodPaletteRaw = ""
    @AppStorage(EchoPreferences.lowerKey) private var echoLowerRaw: Int?
    @AppStorage(EchoPreferences.upperKey) private var echoUpperRaw: Int?
    /// Whether Siri's own tip for "New capsule" still shows (M23 §4E.1). Bound to the
    /// tip's `isVisible`, so dismissing it is remembered: a tip that came back would be a
    /// nag. Default on; nothing ever turns it back on.
    @AppStorage("settings.showsSiriTip") private var showsSiriTip = true

    @State private var showingPaywall = false
    @State private var confirmingCloudDelete = false
    @State private var cloudDeleteFailed = false
    @State private var consentWriteFailed = false
    @State private var eraseFailed = false
    @State private var restoreMessage: String?
    @State private var confirmingExport = false
    @State private var estimatedExportSize = ""
    @State private var isExporting = false
    @State private var exportFailed = false
    @State private var sharePayload: SharePayload?
    /// Where the data export's zip lives until the share sheet is done with it (M20 §4C).
    @State private var exportWorkspace: VideoExportWorkspace?

    private let privacyURL = URL(string: "https://jasonyeyuhe.github.io/soundpost-site/privacy.html")!
    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    private let supportURL = URL(string: "https://jasonyeyuhe.github.io/soundpost-site/")!
    /// The App Store page, for the passive Share / Rate rows in About (M23 D17).
    private let appStoreURL = URL(string: "https://apps.apple.com/app/id6778389097")!

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                Form {
                    notificationsSection
                    listeningSection
                    dataSection
                    iCloudSection
                    // Only when Pro is owned or actually for sale (1.9.0 review, `ProOffer`).
                    // It used to show unconditionally — a Pro row, Restore Purchases and a
                    // footer about what Pro adds, for a product nobody could buy.
                    if store.offer.showsProSection {
                        proSection
                    } else if store.offer.showsPersonalisation(hasChoicesToUndo: hasChoicesToUndo) {
                        personalisationOnlySection
                    }
                    doorsSection
                        .id(Self.doorsSectionID)
                    aboutSection
                }
                #if DEBUG
                .task { await Self.stageScreenshot(proxy) }
                #endif
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showingPaywall) { ProPaywallView() }
            // Cleaned when the sheet is really gone, not on the activity's first
            // callback: cancelling a sub-activity (the Mail composer, Save to Files)
            // calls back while the share sheet can stay up for another try.
            .sheet(item: $sharePayload, onDismiss: {
                exportWorkspace?.clean()
                exportWorkspace = nil
            }) { payload in
                ShareSheet(items: payload.items)
            }
            .confirmationDialog("Export your data?", isPresented: $confirmingExport, titleVisibility: .visible) {
                Button("Export") { startExport() }
            } message: {
                Text("This bundles \(estimatedExportSize) of audio plus a manifest of your notes, moods, places and dates. It's your own data — nothing new leaves your device.")
            }
            .confirmationDialog("Delete my cloud data?", isPresented: $confirmingCloudDelete, titleVisibility: .visible) {
                Button("Delete my cloud data", role: .destructive, action: deleteCloudData)
            } message: {
                Text("This removes the reminder schedule and device tokens Soundpost keeps on its server. Your capsules stay on this device and in iCloud. Far-future reminders fall back to this device's local schedule, which can alert you only while notifications are on for Soundpost.")
            }
            .alert("Couldn't erase what it heard", isPresented: $eraseFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                // Not "please try again": there is nothing for the user to try. The
                // switch is off and stays off, and `applyToDevice` erases whenever
                // consent resolves off — at every launch and every merge — so the app
                // repairs this by itself. Asking someone to retry a privacy action the
                // app will retry anyway invites them to think it did not stick.
                Text("Listening is off. Soundpost couldn't remove the sounds it had already recognised just now, and will try again the next time you open the app.")
            }
            .alert("Couldn't change that setting", isPresented: $consentWriteFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Soundpost couldn't save your listening choice, so nothing was changed. Please try again.")
            }
            .alert("Couldn't delete cloud data", isPresented: $cloudDeleteFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Check your connection and try again. Your cloud data hasn't been changed.")
            }
            .alert("Couldn't prepare the export", isPresented: $exportFailed) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Please try again.")
            }
            .alert("Restore Purchases", isPresented: Binding(get: { restoreMessage != nil }, set: { if !$0 { restoreMessage = nil } })) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(restoreMessage ?? "")
            }
        }
    }

    // MARK: - Notifications

    private var notificationsSection: some View {
        Section {
            Toggle("Show your words on the lock screen", isOn: $personalizedNotifications)
            Button("Open iOS Settings") { openAppSettings() }
        } header: {
            Text("Notifications")
        } footer: {
            Text("Off by default. When on, a capsule's one-line or place can appear in its resurface notification — your private words, shown on the lock screen. Turn notifications on or off for Soundpost in iOS Settings.")
        }
    }

    // MARK: - Your data (export)

    private var dataSection: some View {
        Section {
            Button { prepareExport() } label: {
                HStack {
                    Label("Export my data", systemImage: "square.and.arrow.up.on.square")
                    Spacer()
                    if isExporting { ProgressView() }
                }
            }
            .disabled(isExporting)
        } header: {
            Text("Your data")
        } footer: {
            Text("A copy of every capsule's audio and a manifest of your notes, moods, places and dates. Your own data — nothing new leaves your device.")
        }
    }

    // MARK: - iCloud / delivery

    private var iCloudSection: some View {
        Section {
            Label {
                Text(backupMessage)
            } icon: {
                Image(systemName: backupSymbol)
            }
            .labelStyle(.titleAndIcon)
            if syncMonitor.backup == .iCloud && !cloudOptedOut {
                Button("Delete my cloud data", role: .destructive) { confirmingCloudDelete = true }
            }
        } header: {
            Text("iCloud & delivery")
        }
    }

    // MARK: - Pro

    private var proSection: some View {
        Section {
            Button { showingPaywall = true } label: {
                HStack {
                    Label(store.isPro ? "Soundpost Pro is active" : "Soundpost Pro", systemImage: "waveform.badge.plus")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
            }
            // Reachable for everyone, not just Pro: undoing a colour is never gated
            // (M14 §4F), so a lapsed user can always get back to the defaults.
            personalisationLink
            Button("Restore Purchases") { restore() }
        } header: {
            Text("Soundpost Pro")
        } footer: {
            Text("Soundpost is free — capture, seal, resurface, share, back up, and receive every memory. Pro adds longer recordings, card themes and colours of your own, and never locks a memory.")
        }
    }

    /// With Pro hidden, the Pro section goes and the way into "Make it yours" would go
    /// with it — stranding anyone holding a choice they can no longer make (§4F). So
    /// that one link stays, alone and without the sales footer, for exactly them.
    private var personalisationOnlySection: some View {
        Section { personalisationLink }
    }

    private var personalisationLink: some View {
        NavigationLink {
            PersonalisationSettingsView()
        } label: {
            Label("Make it yours", systemImage: "paintpalette")
        }
    }

    private var hasChoicesToUndo: Bool {
        // The raw keys make SwiftUI watch them; `storedWindow` decides whether what they
        // hold is a real window (it rejects a half-written or corrupt pair).
        let echoKeysPresent = echoLowerRaw != nil && echoUpperRaw != nil
        return !MoodPalette(stored: moodPaletteRaw).isEmpty
            || (echoKeysPresent && EchoPreferences.storedWindow != nil)
    }

    // MARK: - Listening (M15)

    /// The switch writes **through the record**, and the mirror moves only if that
    /// write lands.
    ///
    /// Binding the toggle straight to `@AppStorage` and recording afterwards looked
    /// equivalent and is not: `@AppStorage` moves the mirror the instant the user
    /// flips it, so a failed write left the device acting on an answer that was never
    /// stored. The dangerous direction is turning listening back **on**: the mirror
    /// says yes, capsules recorded in that session get labelled, and then the next
    /// launch resolves the surviving "off" record and erases them. A failed write
    /// would have destroyed data the user had every reason to expect.
    ///
    /// `ListeningConsentStore.set` writes the mirror only after `context.save()`
    /// returns, so on failure the mirror is untouched and the switch springs back —
    /// which is the honest thing for it to do — and the alert says so.
    private var listeningBinding: Binding<Bool> {
        Binding(
            get: { listeningEnabled },
            set: { enabled in
                do {
                    // Record the answer account-wide, not just here. This switch used
                    // to be a per-device `UserDefaults` flag while its effect — the
                    // erase — was account-wide, so a second device with listening
                    // still on would re-analyse the cleared capsules and sync the
                    // labels back (M15 §4I, revised).
                    try ListeningConsentStore.set(enabled, in: modelContext)
                } catch {
                    // Leave no half-applied insert/delete on the shared main context
                    // for the next unrelated save to commit.
                    modelContext.rollback()
                    consentWriteFailed = true
                    Diagnostics.notice("Listening consent could not be recorded; the switch was left unchanged")
                    return
                }
                // Turning it off FORGETS rather than hides. A switch that stopped
                // future analysis while quietly keeping past results would be the
                // dishonest version of this control.
                if !enabled {
                    forgetAllSoundprints()
                } else {
                    // And turning it back on has to undo that, in this session.
                    // Erasing was immediate, so leaving the re-analysis until the next
                    // cold launch made the switch feel one-way: search stays empty, no
                    // capsule mentions a sound, and nothing says anything is pending.
                    // §11H already rejected "one batch per launch" for making the
                    // release-note promise true only after about fifteen launches;
                    // this is the same promise failing for the same reason.
                    let container = modelContext.container
                    Task { await SoundprintBackfill(modelContainer: container).drain() }
                }
                // Erasing the stored labels is necessary but not sufficient: a label
                // may already be baked into a *pending* lock-screen body, and the
                // scheduler skips identifiers it has already scheduled. Re-syncing
                // with the listening state folded into `contentVersion` makes those
                // requests read as stale, so they are removed and rebuilt without it
                // — the §S3 P0, for this switch. Mirrors `deleteCloudData`.
                Task {
                    let capsuleStore = CapsuleStore(context: modelContext)
                    await notifications.sync(capsules: (try? capsuleStore.all()) ?? [], in: modelContext)
                }
            }
        )
    }

    private var listeningSection: some View {
        Section {
            Toggle("Listen to my recordings", isOn: listeningBinding)
        } header: {
            Text("Listening")
        } footer: {
            // The privacy sentence names what is true — the *analysis* is on-device —
            // rather than the stronger "no audio is ever uploaded", which this app
            // cannot claim: `Capsule.audioData` rides the CloudKit-mirrored schema to
            // the user's private database, as the iCloud row in this same screen says.
            // The account-wide sentence is conditional because the claim is. Stated
            // flatly it was false for exactly the people who could not check it: a
            // signed-out user has no iCloud account for the setting to follow, and
            // the iCloud row two sections above was already saying so on the same
            // screen. §1.2 does not have an exemption for a promise that will become
            // true once somebody signs in.
            Text(listeningFooter)
        }
    }

    /// The Listening footer, in the two versions the truth actually comes in.
    private var listeningFooter: LocalizedStringKey {
        syncMonitor.backup == .iCloud
            ? "Soundpost can recognise everyday sounds — rain, birdsong, a train — so your capsules are easier to find later. The listening happens on your device; no audio is sent away to be analysed. What it hears is stored with the capsule and, like your recordings, syncs only to your own private iCloud. This setting follows your iCloud account, so it applies on every device you use Soundpost on — and turning it off erases what it has already heard, everywhere. Each device catches up the next time you open it."
            : "Soundpost can recognise everyday sounds — rain, birdsong, a train — so your capsules are easier to find later. The listening happens on your device; no audio is sent away to be analysed. What it hears is stored with the capsule. This setting applies to this iPhone for now; sign in to iCloud and it will follow your account to your other devices. Turning it off erases what it has already heard."
    }

    /// Clear every stored soundprint. The work itself lives in `SoundprintEraser`
    /// so the test target can reach it — as a private method here it was the one
    /// M15 rule with no coverage, and it is the one the release notes name.
    private func forgetAllSoundprints() {
        do {
            try SoundprintEraser.eraseAll(in: modelContext)
        } catch {
            // The switch is off and the record says so, but what it already heard is
            // still here — which is the half of the sentence the footer promises by
            // name. Logging that quietly would leave the user believing an erase that
            // did not happen.
            eraseFailed = true
            Diagnostics.notice("Clearing soundprints failed")
        }
    }

    // MARK: - Ways to start a capsule (M23 §4E.1)

    /// The doors M20 and M22 built, named where someone looking for them would look —
    /// and nowhere else. Passive: it is here when Settings is open, never presents itself,
    /// and the Siri tip stays gone once dismissed. The phrase is the system's own, drawn
    /// from the shipped App Shortcut; the intent is constructed for the tip, never
    /// performed here. The footer is the qualifier every other door carries.
    private static let doorsSectionID = "settings.doors"

    #if DEBUG
    /// `-screenshotScreen doors` (M23 §4G): the section scrolled to the top, so the iCloud
    /// row above it is out of frame — a capture simulator has no iCloud account, and that
    /// row would say capsules live only on this device, contradicting the listing. The
    /// row is not changed; it is simply not in the photograph, or there is no doors shot.
    private static func stageScreenshot(_ proxy: ScrollViewProxy) async {
        guard AppEnvironment.screenshotScreen == "doors" else { return }
        try? await Task.sleep(for: .milliseconds(400))
        proxy.scrollTo(doorsSectionID, anchor: .top)
    }
    #endif

    private var doorsSection: some View {
        Section {
            if showsSiriTip {
                SiriTipView(intent: OpenCaptureIntent(), isVisible: $showsSiriTip)
            }
            ShortcutsLink()
            Text("Add the “New capsule” widget to your Home Screen.")
            if #available(iOS 18.0, *) {
                Text("Add “New capsule” to Control Center.")
            }
        } header: {
            Text("Ways to start a capsule")
        } footer: {
            Text("Opens Soundpost ready to record. Recording starts only when you tap.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section {
            Link("Privacy Policy", destination: privacyURL)
            Link("Terms of Use", destination: termsURL)
            Link("Help & Support", destination: supportURL)
            // Passive rows (D17): they never present themselves. Sharing sends only the
            // App Store link; rating opens the App Store's own review page.
            ShareLink("Share Soundpost", item: appStoreURL)
            Link("Rate Soundpost", destination: appStoreURL.appending(queryItems: [
                URLQueryItem(name: "action", value: "write-review")
            ]))
        } header: {
            Text("About")
        } footer: {
            Text(versionFooter)
        }
    }

    private var versionFooter: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "Soundpost \(v) (\(b))"
    }

    // MARK: - Actions

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    private func prepareExport() {
        let bytes = CapsuleBulkExporter.estimatedBytes(in: modelContext)
        estimatedExportSize = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        confirmingExport = true
    }

    private func startExport() {
        isExporting = true
        let container = modelContext.container
        Task {
            let exporter = CapsuleBulkExporter(modelContainer: container)
            do {
                let workspace = try VideoExportWorkspace.makeUnique(
                    named: VideoExportWorkspace.dataExportContainerName)
                let url = try await exporter.export(in: workspace)
                exportWorkspace = workspace
                sharePayload = SharePayload(items: [url])
            } catch {
                exportFailed = true
            }
            isExporting = false
        }
    }

    private func restore() {
        Task {
            switch await store.restorePurchases() {
            case .restored: restoreMessage = String(localized: "Your purchases were restored.")
            case .nothingToRestore: restoreMessage = String(localized: "No purchases were found to restore.")
            case .failed: restoreMessage = String(localized: "Couldn't restore purchases. Please check your connection and try again.")
            }
        }
    }

    /// Purge server-side tokens + jobs, then (only on success) opt out + clear each
    /// capsule's `serverJobSyncedAt` so the local planner re-arms, and re-sync.
    /// Moved here from the gallery footer (§S7).
    private func deleteCloudData() {
        Task {
            let purged = await notifications.sealDelivery?.deleteAllCloudData() ?? false
            // `signOut()` moved below the guard. It used to run first, so a failed
            // purge still pruned the token and cleared the registrar — the alert then
            // said "Your cloud data hasn't been changed" while this device had just
            // changed some of it. On the success path nothing moves; only the failure
            // path stops lying.
            guard purged else { cloudDeleteFailed = true; return }
            await registrar.signOut()
            cloudOptedOut = true
            let capsuleStore = CapsuleStore(context: modelContext)
            for capsule in (try? capsuleStore.all()) ?? [] where capsule.serverJobSyncedAt != nil {
                capsule.serverJobSyncedAt = nil
            }
            try? capsuleStore.save()
            await notifications.sync(capsules: (try? capsuleStore.all()) ?? [], in: modelContext)
        }
    }

    // MARK: - iCloud copy (mirrors the gallery footer's honest durability state)

    private var backupMessage: LocalizedStringKey {
        switch syncMonitor.backup {
        case .iCloud:    "Backed up to your iCloud and synced across your devices."
        case .signedOut: "Only on this device — sign in to iCloud to back up your capsules."
        case .quotaFull: "Your iCloud storage is full, so new capsules stay on this device for now."
        case .localOnly: "Capsules live only on this device, so deleting the app erases them."
        }
    }

    private var backupSymbol: String {
        switch syncMonitor.backup {
        case .iCloud:    "checkmark.icloud"
        case .signedOut: "icloud.slash"
        case .quotaFull: "exclamationmark.icloud"
        case .localOnly: "internaldrive"
        }
    }
}
