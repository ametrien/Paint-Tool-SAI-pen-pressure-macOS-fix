// Thumbnail.swift — Finder's icon for a .sai2 file: the picture SAI saved in it
// (Sai2Thumb.swift), scaled to fit the size Finder asks for.
//
// Built into Contents/PlugIns/Thumbnail.appex. Pen and SAI2 Quick Look are both
// built from this file, each in its own repository. Keep the two copies
// identical: a fix here belongs in both.

import AppKit
import QuickLookThumbnailing

@objc(ThumbnailProvider)
final class ThumbnailProvider: QLThumbnailProvider {
    override func provideThumbnail(for request: QLFileThumbnailRequest,
                                   _ handler: @escaping (QLThumbnailReply?, Error?) -> Void) {
        do {
            let p = try Sai2Thumb.read(request.fileURL)
            guard let image = NSImage(data: p.jpeg) else {
                return handler(nil, Sai2Thumb.Failure("the rebuilt JPEG does not open"))
            }
            let k = min(request.maximumSize.width / CGFloat(p.width),
                        request.maximumSize.height / CGFloat(p.height))
            let size = CGSize(width: CGFloat(p.width) * k, height: CGFloat(p.height) * k)
            handler(QLThumbnailReply(contextSize: size, currentContextDrawing: {
                image.draw(in: CGRect(origin: .zero, size: size))
                return true
            }), nil)
        } catch { handler(nil, error) }
    }
}
