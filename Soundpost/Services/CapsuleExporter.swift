import SwiftUI
import UIKit

/// What the share sheet is given for a capsule (M11 §4G): a rendered **card image**,
/// or the finished video. Both are the user's own data, leaving only by their explicit
/// share action; nothing beyond what the share card shows is included (M11 §7).
///
/// Anyone may share (M28 S1). Both payloads ask whether the capsule is **open** at the
/// moment they are made, because the screen's own answer can be out of date: it may have
/// been sealed while its video rendered, or on another device.
enum CapsuleExporter {
    /// Render the dedicated share card to a UIImage at ~@3x (PNG-ready). No deps —
    /// SwiftUI `ImageRenderer` over `ShareCardView`. MainActor-bound.
    ///
    /// Forty lines of note: about 500 characters of Japanese or Chinese, or 1,200 of
    /// English, come out whole. Notes have no length limit, and one of 5,000 characters
    /// made a picture too tall to be written as a PNG.
    @MainActor
    static func cardImage(for capsule: Capsule, scale: CGFloat = 3) -> UIImage? {
        let renderer = ImageRenderer(content: ShareCardView(capsule: capsule, noteLineLimit: 40))
        renderer.scale = scale
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// The picture, alone: an app that takes only pictures may not be offered for a
    /// picture and a sound file together, and the video carries the sound. `nil` if the
    /// capsule is sealed or the card could not be drawn.
    @MainActor
    static func payload(for capsule: Capsule) -> SharePayload? {
        guard capsule.isContentVisible(), let image = cardImage(for: capsule) else { return nil }
        return SharePayload(items: [image])
    }

    /// The finished video, or `nil` if the capsule was sealed while it rendered.
    @MainActor
    static func payload(forVideoAt url: URL, of capsule: Capsule) -> SharePayload? {
        capsule.isContentVisible() ? SharePayload(items: [url]) : nil
    }
}

/// Identifiable wrapper so the share sheet can be presented via `.sheet(item:)`.
struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

/// Thin SwiftUI bridge to `UIActivityViewController` (the system share sheet).
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    /// Called when the sheet finishes — shared, saved, or cancelled alike.
    ///
    /// A shared **video** lives in a temp workspace that must outlive the sheet: the
    /// activity reads the file lazily, so deleting it at presentation time would hand
    /// the user a broken share. This is the signal that the file is finally free to
    /// clean up (M13 §4G / Codex #9).
    var onFinish: (() -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        let onFinish = self.onFinish
        controller.completionWithItemsHandler = { _, _, _, _ in onFinish?() }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
