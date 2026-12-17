#if DEBUG
import Photos
import SwiftUI

/// M25 S3.1 control M1: the shape of the trap M24 S1 fixed. Temporary, never committed.
@MainActor final class M1Control {
    var count = 0
    /// Nothing captured.
    func m1Plain() {
        PHPhotoLibrary.shared().performChanges {
            _ = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: "x")
        } completionHandler: { _, _ in }
    }
    /// A value captured, as the original captured its file URL.
    func m1Capturing(_ url: URL) {
        PHPhotoLibrary.shared().performChanges {
            _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        } completionHandler: { _, _ in }
    }
    /// Main-actor state touched inside the block.
    func m1TouchingState() {
        PHPhotoLibrary.shared().performChanges { self.count += 1 } completionHandler: { _, _ in }
    }
    /// A closure handed on as a value: the block is made from a variable, not a literal.
    func m1PassedOn(_ work: @escaping @MainActor () -> Void) {
        PHPhotoLibrary.shared().performChanges(work) { _, _ in }
    }
    /// The negative: what the fix looks like.
    func m1Fixed(_ url: URL) {
        PHPhotoLibrary.shared().performChanges { @Sendable in
            _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        } completionHandler: { _, _ in }
    }
}
#endif
