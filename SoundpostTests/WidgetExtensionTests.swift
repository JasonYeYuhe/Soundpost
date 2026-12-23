import Foundation
import Testing

/// The widget extension, held from its source and the project file (M22 §4D).
///
/// The extension cannot be imported into this test bundle — its host is the app — so what
/// it is allowed to be is pinned here instead: which files it holds, what it imports, what
/// it may never name, how it opens the app, that its control is iOS 18 only, that its kinds
/// never change, that its strings match the app's, and that the project builds it with one
/// entitlement (the App Group, since M26), no package, no version of its own and the app's
/// deployment target.
/// Every scan first proves it found what it scans, so an empty folder fails (M15 §11P).
struct WidgetExtensionTests {
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    private static let folder = "SoundpostWidget"
    private static let sources = ["ComingUpWidget.swift", "LauncherWidget.swift", "NewCapsuleControl.swift",
                                  "SoundpostWidgets.swift"]
    /// The app's files the extension also compiles: the capture door and the widget's dates.
    private static let shared = ["Soundpost/Services/CaptureDoor.swift", "Soundpost/Services/UpcomingDates.swift"]
    private static let appGroup = "group.com.soundpost.Soundpost"
    private static let comingUpKind = "com.soundpost.Soundpost.widget.comingUp"
    private static let widgetKind = "com.soundpost.Soundpost.widget.newCapsule"
    private static let controlKind = "com.soundpost.Soundpost.control.newCapsule"

    private static func text(_ path: String) throws -> String {
        let url = repo.appending(path: path)
        try #require(FileManager.default.fileExists(atPath: url.path), "\(path) is missing; this guard checks nothing")
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Code without comment lines, so a doc comment may explain what the code must not do.
    private static func code(_ path: String) throws -> String {
        try text(path).split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    private static func extensionCode() throws -> [(String, String)] {
        try sources.map { ("\(folder)/\($0)", try code("\(folder)/\($0)")) }
    }

    // MARK: Source

    /// Exactly these files: a new one is a new decision, made here on purpose.
    @Test func theExtensionHoldsExactlyItsFiles() throws {
        let found = try FileManager.default.contentsOfDirectory(atPath: Self.repo.appending(path: Self.folder).path)
            .filter { !$0.hasPrefix(".") }.sorted()
        #expect(found == (Self.sources + ["Localizable.xcstrings"]).sorted(), "\(found)")
    }

    @Test func itImportsOnlyTheWidgetFrameworks() throws {
        for (path, code) in try Self.extensionCode() {
            let imports = Set(code.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.hasPrefix("import ") })
            #expect(!imports.isEmpty, "\(path) imports nothing; the scan read the wrong file")
            #expect(imports.isSubset(of: ["import SwiftUI", "import WidgetKit", "import AppIntents"]), "\(path): \(imports)")
        }
    }

    /// No capture code, no Pro, no store, and no API that would need a privacy manifest
    /// the extension does not have — in its own files and in the shared ones.
    @Test func itNamesNothingItMustNot() throws {
        let forbidden = [#"CaptureRequests"#, #"NotificationCoordinator"#, #"startRecording"#, #"\bPro\b"#,
                         #"\bPro[A-Z]\w*"#, #"StoreKit"#, #"StoreService"#, #"UserDefaults"#, #"@AppStorage"#,
                         #"URLSession"#, #"FileManager"#, #"systemUptime"#, #"mach_absolute_time"#,
                         #"OpenCaptureIntent"#]
        for (path, code) in try Self.extensionCode() {
            for pattern in forbidden {
                #expect(code.range(of: pattern, options: .regularExpression) == nil, "\(path) names \(pattern)")
            }
        }
        for path in Self.shared {
            // The one use of `FileManager` allowed: asking where the App Group's folder is.
            let code = try Self.code(path).replacingOccurrences(
                of: "FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)", with: "")
            for pattern in [#"UserDefaults"#, #"@AppStorage"#, #"URLSession"#, #"FileManager"#, #"systemUptime"#,
                            #"mach_absolute_time"#, #"SwiftData"#, #"ModelContext"#] {
                #expect(code.range(of: pattern, options: .regularExpression) == nil, "\(path) names \(pattern)")
            }
        }
    }

    /// "Coming up" knows dates and which of the two kinds, and never the store (M26).
    @Test func theWidgetsDatesCarryNothingAboutACapsule() throws {
        let code = try Self.code("Soundpost/Services/UpcomingDates.swift")
        #expect(code.contains("""
            struct Item: Codable, Hashable, Sendable {
                let date: Date
                let kind: Kind
            }
        """), "an item carries something other than a date and a kind")
        #expect(code.contains("static let group = \"\(Self.appGroup)\""))
    }

    /// Home Screen families only: a date alone can give away an anniversary, so there is no
    /// Lock Screen face, and the dates are redacted wherever a locked phone shows the widget.
    @Test func comingUpStaysOffTheLockScreen() throws {
        let code = try Self.code("\(Self.folder)/ComingUpWidget.swift")
        #expect(code.contains(".supportedFamilies([.systemSmall, .systemMedium])"))
        #expect(!code.contains("accessory"), "a Lock Screen family")
        #expect(code.contains("return [.lockScreen, .standBy, .carPlay, .iPhoneWidgetsOnMac]"))
        #expect(code.contains("return [.lockScreen, .standBy, .iPhoneWidgetsOnMac]"))
        #expect(code.components(separatedBy: ".privacySensitive()").count == 3, "both faces that show a date")
        #expect(code.contains(".containerBackground("), "iOS 17 shows a placeholder without one")
    }

    /// The whole widget is the door, and only through the app's URL handler: no button
    /// that runs an intent in the extension, no second link.
    @Test func theWholeWidgetOpensTheAppThroughTheDoor() throws {
        let all = try Self.extensionCode().map(\.1).joined(separator: "\n")
        #expect(all.components(separatedBy: ".widgetURL(CaptureDoor.newCapsuleURL)").count == 2,
                "the launcher must set the door's URL exactly once")
        #expect(!all.contains("Button(intent:"))
        #expect(!all.contains("Link("))
        #expect(!all.contains(".widgetURL(URL("), "a URL other than the door's")
    }

    /// The control is iOS 18 only; the extension's deployment target is 17.0.
    @Test func theControlIsBehindIOS18AndOpensThroughTheControlIntent() throws {
        let bundle = try Self.code("\(Self.folder)/SoundpostWidgets.swift")
        #expect(bundle.contains("if #available(iOS 18.0, *) {\n            NewCapsuleControl()\n        }"))
        #expect(bundle.components(separatedBy: "NewCapsuleControl()").count == 2, "the control outside its guard")
        let control = try Self.code("\(Self.folder)/NewCapsuleControl.swift")
        #expect(control.contains("@available(iOS 18.0, *)\nstruct NewCapsuleControl: ControlWidget"))
        #expect(control.contains("ControlWidgetButton(action: NewCapsuleControlIntent())"))
    }

    /// A placed widget or control is bound to its kind; a new kind deletes it from the
    /// person's Home Screen or Control Center. The debug-only gate's premise for the
    /// extension's binary is the widget kind, so it must stay the same string too.
    @Test func theKindsNeverChange() throws {
        #expect(try Self.code("\(Self.folder)/LauncherWidget.swift").contains("static let kind = \"\(Self.widgetKind)\""))
        #expect(try Self.code("\(Self.folder)/NewCapsuleControl.swift").contains("static let kind = \"\(Self.controlKind)\""))
        #expect(try Self.code("\(Self.folder)/ComingUpWidget.swift").contains("static let kind = UpcomingDates.widgetKind"))
        #expect(try Self.code("Soundpost/Services/UpcomingDates.swift")
            .contains("static let widgetKind = \"\(Self.comingUpKind)\""))
        #expect(try Self.text("scripts/check-debug-only.sh").contains("SoundpostWidgetExtension) printf '%s' \"\(Self.widgetKind)\""))
    }

    @Test func theLauncherOffersTheThreeFamiliesAndNoContent() throws {
        let launcher = try Self.code("\(Self.folder)/LauncherWidget.swift")
        #expect(launcher.contains(".supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])"))
        #expect(launcher.contains("policy: .never"), "a launcher has nothing to refresh")
        #expect(launcher.contains(".containerBackground("), "iOS 17 shows a placeholder without one")
    }

    // MARK: What 1.12.0 shipped without a test (M23 §4E.3)

    /// The launcher's body: `LauncherView` from `struct LauncherView` to the end of the file.
    private static func launcherView() throws -> String {
        let launcher = try code("\(folder)/LauncherWidget.swift")
        let start = try #require(launcher.range(of: "struct LauncherView: View {"), "no LauncherView; this pin checks nothing")
        return String(launcher[start.lowerBound...])
    }

    /// M22 D14: suggested everywhere but CarPlay (iOS 26+) and a Mac's iPhone widgets.
    @Test func theLauncherIsDisfavouredOnlyOnCarPlayAndMac() throws {
        let launcher = try Self.code("\(Self.folder)/LauncherWidget.swift")
        #expect(launcher.contains("""
                if #available(iOS 26.0, *) {
                    return [.carPlay, .iPhoneWidgetsOnMac]
                }
                return [.iPhoneWidgetsOnMac]
        """), "the disfavoured locations changed")
        #expect(launcher.contains(".disfavoredLocations(Self.disfavored, for: [.systemSmall])"))
    }

    /// Every glyph follows the tint of a tinted or Lock Screen face, and the circular face
    /// keeps its system background.
    @Test func everyGlyphIsAccentableAndTheCircleHasItsBackground() throws {
        let view = try Self.launcherView()
        let lines = view.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let glyphs = lines.indices.filter { lines[$0].hasPrefix("Image(systemName: \"waveform\")") }
        #expect(glyphs.count == 3, "\(glyphs.count) waveform glyphs")
        let views = ["Image(", "Text(", "Spacer(", "ZStack", "HStack", "VStack", "AccessoryWidgetBackground("]
        for index in glyphs {
            // Its modifiers: the lines after it, up to the next view.
            let modifiers = lines[(index + 1)...].prefix { line in !views.contains { line.hasPrefix($0) } && line != "}" }
            #expect(modifiers.contains(".widgetAccentable()"), "the glyph at line \(index) is not accentable")
        }
        #expect(view.components(separatedBy: "AccessoryWidgetBackground()").count == 2, "AccessoryWidgetBackground() once")
        let circular = try #require(view.range(of: "case .accessoryCircular:"))
        let rectangular = try #require(view.range(of: "case .accessoryRectangular:"))
        let background = try #require(view.range(of: "AccessoryWidgetBackground()"))
        #expect(circular.upperBound < background.lowerBound && background.upperBound < rectangular.lowerBound,
                "the background is not inside the circular face")
    }

    /// The face shows nothing a timeline could carry: the closure discards its entry and
    /// the view holds nothing but the family it draws.
    @Test func theFaceReadsNothingFromTheTimeline() throws {
        let launcher = try Self.code("\(Self.folder)/LauncherWidget.swift")
        #expect(launcher.contains("""
                StaticConfiguration(kind: Self.kind, provider: LauncherProvider()) { _ in
                    LauncherView()
                }
        """), "the configuration hands the view something from its entry")
        let view = try Self.launcherView()
        let stored = view.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { ($0.hasPrefix("let ") || $0.hasPrefix("var ") || $0.hasPrefix("@") || $0.hasPrefix("private let ")
                       || $0.hasPrefix("private var ")) && !$0.contains("some View") && !$0.hasPrefix("@ViewBuilder") }
        #expect(stored == ["@Environment(\\.widgetFamily) private var family"], "\(stored)")
    }

    /// One VoiceOver element per face, "New capsule": the modifiers sit on `face` in
    /// `body`, and none inside the switch.
    @Test func everyFaceReadsAsOneNewCapsule() throws {
        let view = try Self.launcherView()
        #expect(view.contains("""
                face
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("New capsule")
                    .widgetURL(CaptureDoor.newCapsuleURL)
        """), "the face is not one element labelled New capsule, applied before .widgetURL")
        let faces = try #require(view.range(of: "private var face: some View {"))
        let inside = view[faces.lowerBound...]
        #expect(!inside.contains(".accessibilityElement(") && !inside.contains(".accessibilityLabel("),
                "an accessibility modifier inside the switch")
    }

    // MARK: Strings — the extension looks them up in its own bundle

    private static func catalog(_ path: String) throws -> [String: [String: String]] {
        let data = try Data(contentsOf: repo.appending(path: path))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(json["strings"] as? [String: [String: Any]])
        return strings.mapValues { entry in
            let locs = entry["localizations"] as? [String: [String: [String: String]]] ?? [:]
            return locs.compactMapValues { $0["stringUnit"]?["value"] }
        }
    }

    /// Every key the extension shares with the app is translated exactly as the app
    /// translates it: one product, one voice. The new keys are the widgets' descriptions
    /// and the two sentences "Coming up" shows when it has no date.
    @Test func theExtensionsStringsAreTheApps() throws {
        let app = try Self.catalog("Soundpost/Localizable.xcstrings")
        let ext = try Self.catalog("\(Self.folder)/Localizable.xcstrings")
        let new: Set = ["Opens Soundpost ready to record. Nothing records until you tap the record button.",
                        "The next days a capsule opens or echoes. It shows dates only, never what is in a capsule.",
                        "Nothing is coming up.", "Open Soundpost to show your dates here."]
        #expect(Set(ext.keys) == new.union(["Capsule", "New capsule", "Coming up", "Opens", "Echo",
                                            "Opens Soundpost ready to record. Recording starts only when you tap."]))
        for (key, translations) in ext where !new.contains(key) {
            #expect(translations == app[key], "\(key) is translated differently in the extension")
        }
        for key in new {
            #expect(Set(ext[key]?.keys ?? [:].keys) == ["ja", "zh-Hans"], "\(key)")
        }
    }

    // MARK: The project

    private static func project() throws -> [String: [String: Any]] {
        let data = try Data(contentsOf: repo.appending(path: "Soundpost.xcodeproj/project.pbxproj"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        return try #require(plist["objects"] as? [String: [String: Any]])
    }

    private static func target(_ name: String, in objects: [String: [String: Any]]) throws -> (String, [String: Any]) {
        let match = objects.first { $0.value["isa"] as? String == "PBXNativeTarget" && $0.value["name"] as? String == name }
        let found = try #require(match, "no target \(name)")
        return (found.key, found.value)
    }

    private static func settings(_ target: [String: Any], in objects: [String: [String: Any]]) throws -> [[String: Any]] {
        let list = try #require(objects[target["buildConfigurationList"] as? String ?? ""])
        return (list["buildConfigurations"] as? [String] ?? []).compactMap { objects[$0]?["buildSettings"] as? [String: Any] }
    }

    @Test func theProjectBuildsTheExtensionWithNothingExtra() throws {
        let objects = try Self.project()
        let (id, ext) = try Self.target("SoundpostWidgetExtension", in: objects)
        #expect(ext["productType"] as? String == "com.apple.product-type.app-extension")
        let roots = (ext["fileSystemSynchronizedGroups"] as? [String] ?? []).compactMap { objects[$0]?["path"] as? String }
        #expect(roots == [Self.folder], "the extension owns one folder and no other: \(roots)")
        #expect((ext["packageProductDependencies"] as? [String] ?? []).isEmpty, "the extension links a package")

        // Exactly these files of the app's, added by one membership exception.
        var added: [String] = []
        for group in objects.values where group["isa"] as? String == "PBXFileSystemSynchronizedRootGroup" {
            for exception in (group["exceptions"] as? [String] ?? []).compactMap({ objects[$0] })
            where exception["target"] as? String == id {
                added += (exception["membershipExceptions"] as? [String] ?? []).map { "\(group["path"] ?? "")/\($0)" }
            }
        }
        #expect(added == Self.shared, "\(added)")

        let configs = try Self.settings(ext, in: objects)
        #expect(configs.count == 2)
        for s in configs {
            #expect(s["CODE_SIGN_ENTITLEMENTS"] as? String == "SoundpostWidget.entitlements")
            #expect(s["MARKETING_VERSION"] == nil && s["CURRENT_PROJECT_VERSION"] == nil, "a version of its own")
            #expect(s["IPHONEOS_DEPLOYMENT_TARGET"] as? String == "17.0")
            #expect(s["APPLICATION_EXTENSION_API_ONLY"] as? String == "YES")
            #expect(s["SKIP_INSTALL"] as? String == "YES", "the archive would not be an app archive")
            #expect(s["PRODUCT_BUNDLE_IDENTIFIER"] as? String == "com.soundpost.Soundpost.Widgets")
            #expect(s["INFOPLIST_FILE"] as? String == "SoundpostWidget-Info.plist")
            // The app's language mode, which is Swift 6 since M24 S1.
            #expect(s["SWIFT_VERSION"] as? String == "6.0")
            for key in s.keys where key.hasPrefix("SWIFT_DEFAULT_ACTOR_ISOLATION") || key.hasPrefix("SWIFT_APPROACHABLE") {
                Issue.record("a template concurrency setting: \(key)")
            }
        }
    }

    /// The app embeds the extension and builds it first.
    @Test func theAppEmbedsTheExtension() throws {
        let objects = try Self.project()
        let (extID, ext) = try Self.target("SoundpostWidgetExtension", in: objects)
        let (_, app) = try Self.target("Soundpost", in: objects)
        let product = try #require(ext["productReference"] as? String)
        let phases = (app["buildPhases"] as? [String] ?? []).compactMap { objects[$0] }
        let embed = try #require(phases.first { $0["isa"] as? String == "PBXCopyFilesBuildPhase" }, "nothing embeds it")
        #expect(embed["dstSubfolderSpec"] as? String == "13", "not copied into PlugIns")
        let refs = (embed["files"] as? [String] ?? []).compactMap { objects[$0]?["fileRef"] as? String }
        #expect(refs == [product])
        let deps = (app["dependencies"] as? [String] ?? []).compactMap { objects[$0]?["target"] as? String }
        #expect(deps.contains(extID))
    }

    /// One App Group, the same in both, and nothing else for the extension: no iCloud, no
    /// push, no keychain (M26). The store stays out of it (`StoreLocationTests`).
    @Test func bothTargetsShareOneAppGroupAndTheExtensionHasNothingElse() throws {
        let entitlements = try FileManager.default.subpathsOfDirectory(atPath: Self.repo.path)
            .filter { $0.hasSuffix(".entitlements") && !$0.contains("/build/") && !$0.hasPrefix("build/") && !$0.hasPrefix(".") }
        #expect(entitlements.sorted() == ["Soundpost/Soundpost.entitlements", "SoundpostWidget.entitlements"],
                "\(entitlements)")
        let key = "com.apple.security.application-groups"
        let app = try #require(NSDictionary(contentsOf: Self.repo.appending(path: "Soundpost/Soundpost.entitlements")))
        let ext = try #require(NSDictionary(contentsOf: Self.repo.appending(path: "SoundpostWidget.entitlements")))
        #expect(app[key] as? [String] == [Self.appGroup])
        #expect(ext as? [String: [String]] == [key: [Self.appGroup]], "\(ext)")
    }

    @Test func theExtensionsInfoPlistIsAWidgetWithNoVersionOfItsOwn() throws {
        let plist = try #require(NSDictionary(contentsOf: Self.repo.appending(path: "SoundpostWidget-Info.plist")))
        let point = (plist["NSExtension"] as? [String: Any])?["NSExtensionPointIdentifier"] as? String
        #expect(point == "com.apple.widgetkit-extension")
        #expect(plist["CFBundleShortVersionString"] == nil && plist["CFBundleVersion"] == nil)
        #expect(plist["UIBackgroundModes"] == nil)
    }
}
