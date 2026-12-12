// Preview.swift — the space bar preview of a .sai2 file: the picture SAI saved
// in it (Sai2Thumb.swift), handed to Quick Look as a JPEG.
//
// Built into Contents/PlugIns/Preview.appex. Pen and SAI2 Quick Look are both
// built from this file, each in its own repository. Keep the two copies
// identical: a fix here belongs in both.

import Quartz
import UniformTypeIdentifiers

@objc(PreviewProvider)
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let p = try Sai2Thumb.read(request.fileURL)
        return QLPreviewReply(dataOfContentType: .jpeg,
                              contentSize: CGSize(width: p.width, height: p.height)) { _ in p.jpeg }
    }
}
