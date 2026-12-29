import Foundation

/// Whether a video of a capsule may be made (M13 §4E).
///
/// Pure and value-driven, so the rule is unit-testable without SwiftData or a view.
/// Anyone may: sharing is not part of Pro (M28 S1). What it asks is whether the capsule
/// is open and whether there is a sound on this device to put in the video.
///
/// The screen asks it twice — to decide whether to offer the video at all, and again at
/// the tap. It says nothing about the end of the render: a capsule can be sealed while
/// its video is being made, so `CapsuleExporter.payload(forVideoAt:of:)` asks once more
/// before the file goes to the share sheet.
enum VideoExportPolicy {
    enum Decision: Equatable, Sendable {
        /// Go ahead and render.
        case allowed
        /// The capsule is still sealed, or its sound is not on this device.
        case nothingToExport
    }

    /// - Parameters:
    ///   - isContentVisible: whether the user can already see this capsule's content.
    ///   - hasAudio: whether a clip actually exists to render (video needs sound; the
    ///     *image* share does not, which is why this is video-specific).
    static func decide(isContentVisible: Bool, hasAudio: Bool) -> Decision {
        // A sealed-not-due capsule cannot be exported at all. The locked detail view
        // hosts no export affordance (M11 §4G), so this is a second, testable line of
        // defence rather than the only one.
        isContentVisible && hasAudio ? .allowed : .nothingToExport
    }

    /// The same decision for a concrete capsule. `@MainActor` because reading a
    /// SwiftData model is; `audioSource` is the established dual-read that prefers
    /// the durable blob and falls back to a legacy on-disk clip.
    @MainActor
    static func decide(
        for capsule: Capsule,
        now: Date = .now,
        audioStore: AudioStore = AudioStore()
    ) -> Decision {
        // Asked first, so a sealed capsule's sound is not even read.
        guard capsule.isContentVisible(now: now) else { return .nothingToExport }
        let hasAudio: Bool
        switch capsule.audioSource {
        case .data: hasAudio = true
        case .file(let name): hasAudio = audioStore.fileExists(name)
        case .none: hasAudio = false
        }
        return decide(isContentVisible: true, hasAudio: hasAudio)
    }
}
