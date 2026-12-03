import CoreGraphics
import Foundation

enum FitMode: String, CaseIterable, Identifiable {
    case stretch = "Stretch to fill"
    case contain = "Keep proportions"
    var id: String { rawValue }
}

/// Builds the output PDF: the image placed in every label slot, clipped to the
/// slot's rounded corners. The template's own outlines are not drawn.
enum LabelRenderer {
    static func pdf(image: CGImage, template: LabelTemplate, fit: FitMode) -> Data {
        let data = NSMutableData()
        var box = template.pageBox
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }

        let iw = CGFloat(image.width), ih = CGFloat(image.height)
        ctx.beginPDFPage(nil)
        for slot in template.labels {
            ctx.saveGState()
            let r = template.cornerRadius
            ctx.addPath(CGPath(roundedRect: slot, cornerWidth: r, cornerHeight: r, transform: nil))
            ctx.clip()

            var dest = slot
            if fit == .contain {
                let s = min(slot.width / iw, slot.height / ih)
                let size = CGSize(width: iw * s, height: ih * s)
                dest = CGRect(x: slot.midX - size.width / 2, y: slot.midY - size.height / 2,
                              width: size.width, height: size.height)
            }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: dest)
            ctx.restoreGState()
        }
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }
}
