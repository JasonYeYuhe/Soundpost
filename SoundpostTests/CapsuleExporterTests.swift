import Testing
import Foundation
import UIKit
@testable import Soundpost

/// The card as a picture (M11 §4G/§7). Who may share what is `SharingTests`.
@MainActor
struct CapsuleExporterTests {
    private func captured() throws -> Capsule {
        let capsule = Capsule()
        try capsule.transition(to: .recording)
        try capsule.transition(to: .captured)
        capsule.durationSeconds = 7
        capsule.waveformSamples = [0.2, 0.9, 0.4, 0.6]
        capsule.note = "morning rain"
        capsule.mood = .calm
        return capsule
    }

    @Test func cardImageRendersAtRequestedScale() throws {
        let capsule = try captured()
        let image = try #require(CapsuleExporter.cardImage(for: capsule, scale: 3))
        // ShareCardView is 360pt wide → 1080px at @3x; a real, non-empty raster.
        #expect(image.scale == 3)
        #expect(image.size.width == 360)
        #expect(image.size.height > 0)
    }
}
