import Foundation
import Testing
import UIKit
@testable import Soundpost

/// Sharing a capsule as a picture or a video (M28 S1): anyone may, for any capsule that
/// is open, and never for one that is still sealed.
@MainActor
struct SharingTests {
    private func captured(audioData: Data? = Data([1, 2, 3])) throws -> Capsule {
        let capsule = Capsule()
        try capsule.transition(to: .recording)
        try capsule.transition(to: .captured)
        capsule.audioData = audioData
        capsule.durationSeconds = 7
        capsule.waveformSamples = [0.2, 0.9, 0.4, 0.6]
        capsule.note = "morning rain"
        capsule.mood = .calm
        return capsule
    }

    private func seal(_ capsule: Capsule) throws {
        try capsule.transition(to: .sealed)
        capsule.sealUntil = Date(timeIntervalSinceNow: 60 * 60 * 24 * 365)
    }

    // MARK: - Who may share

    @Test func anyoneMayShareAnOpenCapsule() throws {
        let capsule = try captured()
        #expect(CapsuleExporter.payload(for: capsule) != nil)
        #expect(VideoExportPolicy.decide(for: capsule) == .allowed)
    }

    // MARK: - What may be shared

    /// The locked screen has no share button, but the capsule can be sealed elsewhere, or
    /// a moment earlier, so the picture is refused here too.
    @Test func aSealedCapsuleGivesNoPicture() throws {
        let capsule = try captured()
        try seal(capsule)
        #expect(CapsuleExporter.payload(for: capsule) == nil)
    }

    /// "Seal to the future" is off while a video renders, but another device can seal the
    /// capsule in that time. The finished file must not reach the share sheet.
    @Test func aCapsuleSealedWhileItsVideoRenderedIsNotShared() throws {
        let capsule = try captured()
        let finished = URL(fileURLWithPath: "/tmp/finished.mp4")
        #expect(CapsuleExporter.payload(forVideoAt: finished, of: capsule)?.items.count == 1)
        try seal(capsule)
        #expect(CapsuleExporter.payload(forVideoAt: finished, of: capsule) == nil)
    }

    /// One picture and nothing beside it: an app that takes only pictures may not be
    /// offered for a picture and a sound file together.
    @Test func thePictureIsSharedAlone() throws {
        let payload = try #require(CapsuleExporter.payload(for: try captured()))
        #expect(payload.items.count == 1)
        #expect(payload.items.first is UIImage)
    }

    /// Notes have no length limit. A 5,000-character one made a picture so tall that it could
    /// not be written as a PNG at all, and the share sheet was handed something nobody could save.
    @Test func aVeryLongNoteStillGivesAPictureThatCanBeSaved() throws {
        let capsule = try captured()
        capsule.note = String(repeating: "窓をたたく雨の音と、やかんの音。", count: 300)
        let picture = try #require(CapsuleExporter.cardImage(for: capsule))
        #expect(picture.pngData() != nil)
    }

    /// The place can be a street address (`LocationProvider` takes the placemark's own
    /// name first), and the card carries the date and time beside it. Compared as pixels,
    /// so it holds however the card is laid out.
    @Test func thePlaceIsOnNeitherCard() throws {
        let without = try captured()
        let with = try captured()
        with.createdAt = without.createdAt
        with.place = Place(latitude: 35.7148, longitude: 139.7753, name: "1-2-3 Ueno Park")

        let pictures = try [with, without].map { try #require(CapsuleExporter.cardImage(for: $0)?.pngData()) }
        #expect(pictures[0] == pictures[1])
        let videoCards = try [with, without].map {
            try #require(VideoExporter.cardImage(for: $0, targetWidth: 907)?.pngData())
        }
        #expect(videoCards[0] == videoCards[1])
    }

    /// The card's height is rarely a whole number of pixels. The last row was then left
    /// undrawn, and every shared picture ended in a black line.
    @Test func noEdgeOfEitherCardIsLeftUndrawn() throws {
        for note in [nil, "rain", String(repeating: "窓をたたく雨の音。", count: 12)] {
            let capsule = try captured()
            capsule.note = note
            for card in [CapsuleExporter.cardImage(for: capsule), VideoExporter.cardImage(for: capsule, targetWidth: 907)] {
                let image = try #require(card?.cgImage)
                #expect(try Self.darkestEdgePixel(of: image) > 200, "\(image.width)x\(image.height)")
            }
        }
    }

    /// Without a mood the app is orange everywhere. An `ImageRenderer` has no app around it, so
    /// `Color.accentColor` came out as the system's blue, above an orange waveform in the video.
    @Test func aCardWithoutAMoodIsInTheAppsOwnColour() throws {
        let capsule = try captured()
        capsule.mood = nil
        for card in [CapsuleExporter.cardImage(for: capsule, scale: 1), VideoExporter.cardImage(for: capsule, targetWidth: 360)] {
            // In the disc behind the symbol: 24 points in, 44 across.
            let disc = try #require(card?.cgImage?.cropping(to: CGRect(x: 44, y: 28, width: 1, height: 1)))
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = try #require(CGContext(
                data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(disc, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            #expect(pixel[0] > pixel[2], "red \(pixel[0]), blue \(pixel[2])")
        }
    }

    private static func darkestEdgePixel(of image: CGImage) throws -> UInt8 {
        let (width, height) = (image.width, image.height)
        var gray = [UInt8](repeating: 0, count: width * height)
        try gray.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        let rows = [0, height - 1].flatMap { y in (0..<width).map { gray[y * width + $0] } }
        let columns = [0, width - 1].flatMap { x in (0..<height).map { gray[$0 * width + x] } }
        return try #require((rows + columns).min())
    }

    // MARK: - The screen (read from source: there is no UI-test target)

    /// While a video renders, nothing on the screen may seal, change or delete the capsule,
    /// or open a sheet the finished video's own sheet would be lost behind.
    @Test func sealAndTheMoreMenuAreOffWhileAVideoRenders() throws {
        let code = try Self.detailScreen()
        for opener in ["Button { showingSeal = true }", "Button { showingEdit = true }"] {
            let start = try #require(code.range(of: opener), "\(opener) is gone")
            // Up to the end of the control it belongs to: the seal button's own modifiers,
            // or the More menu's, whichever comes next.
            let rest = code[start.upperBound...].prefix(900)
            #expect(rest.contains(".disabled(isExportingVideo)"), "\(opener) works during a render")
        }
    }

    /// The video is offered only where there is a sound to put in it, and what the share
    /// sheet gets always comes from `CapsuleExporter`, which asks whether the capsule is open.
    @Test func theScreenOffersAndHandsOverOnlyWhatThePolicyAllows() throws {
        let code = try Self.detailScreen()
        let video = try #require(code.range(of: "Button(action: exportVideoTapped)"))
        #expect(code[..<video.lowerBound].suffix(120).contains("== .allowed {"))
        #expect(!code.contains("SharePayload(items:"))
        #expect(!code.contains("ProPaywallView("))
        #expect(!code.contains("StoreService"))
    }

    /// Playback moves 20 times a second. Read in the screen's own body, that rebuilt the open
    /// share menu each time, and nothing in it answered a tap until the sound ended.
    @Test func onlyTheWaveformFollowsPlayback() throws {
        let code = try Self.detailScreen()
        let waveform = try #require(code.range(of: "private struct PlayingWaveform: View {"))
        #expect(!code[..<waveform.lowerBound].contains("player.progress"))
        #expect(code[waveform.upperBound...].contains("player.progress"))
    }

    private static func detailScreen() throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Soundpost/Views/CapsuleDetailView.swift")
        return try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }
}
