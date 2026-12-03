import AppKit
import ImageIO
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    /// The one model, shared by the window and the app delegate (files opened from Finder/Dock).
    static let shared = AppModel()

    @Published var image: CGImage?
    @Published var imageName = "label"
    @Published var template: LabelTemplate?
    @Published var fit: FitMode = .stretch { didSet { regenerate() } }
    @Published var pdfData: Data?
    @Published var message: String?

    init() {
        do { template = try LabelTemplate.bundled() } catch { message = error.localizedDescription }
    }

    // MARK: Input

    func pasteFromClipboard() {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self],
                                     options: [.urlReadingFileURLsOnly: true]) as? [URL],
           let url = urls.first {
            loadImage(url: url)
            return
        }
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            if let data = pb.data(forType: type), let img = Self.cgImage(data: data) {
                setImage(img, name: "pasted")
                return
            }
        }
        if let ns = NSImage(pasteboard: pb),
           let img = ns.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            setImage(img, name: "pasted")
            return
        }
        message = "The clipboard has no image. Copy a PNG (or its file in Finder) and paste again."
    }

    func loadImage(url: URL) {
        guard let data = try? Data(contentsOf: url), let img = Self.cgImage(data: data) else {
            message = "\(url.lastPathComponent) is not an image this app can read."
            return
        }
        setImage(img, name: url.deletingPathExtension().lastPathComponent)
    }

    func openImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .tiff, .image]
        if panel.runModal() == .OK, let url = panel.url { loadImage(url: url) }
    }

    func chooseTemplate() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            template = try LabelTemplate.load(url: url)
            message = nil
            regenerate()
        } catch {
            message = error.localizedDescription
        }
    }

    func useBundledTemplate(_ name: String) { useTemplate(nameOrPath: name) }

    /// Loads a built-in template by name, or a template PDF by path.
    func useTemplate(nameOrPath: String) {
        do {
            template = try LabelTemplate.resolve(nameOrPath)
            message = nil
        } catch {
            message = error.localizedDescription
        }
        regenerate()
    }

    private func setImage(_ img: CGImage, name: String) {
        image = img
        imageName = name
        message = nil
        regenerate()
    }

    private static func cgImage(data: Data) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    // MARK: Output

    func regenerate() {
        guard let image, let template else { pdfData = nil; return }
        pdfData = LabelRenderer.pdf(image: image, template: template, fit: fit)
    }

    func savePDF() {
        guard let pdfData else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "\(template?.name ?? "labels")-\(imageName).pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try pdfData.write(to: url) } catch { message = error.localizedDescription }
    }

    /// Opens the system print dialog for the label sheet at actual size (100%),
    /// so the images line up with the labels on the sheet.
    func printPDF() {
        guard let pdfData, let doc = PDFDocument(data: pdfData) else { return }
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        if let box = template?.pageBox { info.paperSize = box.size }
        info.topMargin = 0; info.bottomMargin = 0
        info.leftMargin = 0; info.rightMargin = 0
        info.horizontalPagination = .clip
        info.verticalPagination = .clip
        info.isHorizontallyCentered = true
        info.isVerticallyCentered = true
        info.jobDisposition = .spool
        guard let op = doc.printOperation(for: info, scalingMode: .pageScaleNone, autoRotate: false) else {
            message = "This PDF could not be sent to the printer."
            return
        }
        op.jobTitle = "\(template?.name ?? "labels")-\(imageName)"
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            op.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            op.run()
        }
    }

    // MARK: Info

    var details: [String] {
        var lines: [String] = []
        if let t = template {
            let s = t.labelSize
            lines.append("Template: \(t.name), \(t.labels.count) labels, "
                + (t.isRound ? String(format: "%.3f in circles", s.width / 72)
                             : String(format: "%.3f × %.3f in", s.width / 72, s.height / 72)))
        }
        if let img = image {
            lines.append("Image: \(imageName), \(img.width) × \(img.height) px")
            if let t = template, t.labelSize.width > 0 {
                lines.append(String(format: "Print resolution: ~%.0f dpi",
                                    CGFloat(img.width) / (t.labelSize.width / 72)))
            }
        }
        return lines
    }

    /// The image shape the current template's labels expect, e.g. "3:2" or "1:1 (square)".
    var idealShape: String {
        guard let t = template else { return "3:2" }
        if t.isRound { return "1:1 (square)" }
        return String(format: "%.2f:1", t.labelAspect)
    }

    /// Shown when the image's shape differs from the label's by more than ~5%:
    /// the image is still resized to fit, but it will look stretched (or get margins).
    var ratioWarning: String? {
        guard let img = image, let t = template else { return nil }
        let ratio = CGFloat(img.width) / CGFloat(img.height)
        guard abs(ratio / t.labelAspect - 1) > 0.05 else { return nil }
        return String(format: "Image is %.2f:1; these labels want %@.", ratio, idealShape)
            + (fit == .stretch ? " It will be resized and visibly stretched." : " It will have white margins.")
    }
}
