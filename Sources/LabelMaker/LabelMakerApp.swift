import AppKit
import ImageIO
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched with `swift run` (no .app bundle).
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        Task { @MainActor in Self.applyLaunchArguments() }
    }

    /// `LabelMaker [IMAGE] [--template OL5375|T.pdf]` opens the window with that image
    /// and template already loaded.
    @MainActor private static func applyLaunchArguments() {
        let args = Array(CommandLine.arguments.dropFirst())
        let model = AppModel.shared
        var i = 0
        while i < args.count {
            let arg = args[i]
            if arg == "--template", let t = args[safe: i + 1] {
                model.useTemplate(nameOrPath: t)
                i += 1
            } else if arg.hasPrefix("-") {
                // Skip flags macOS or Xcode adds (-psn_…, -NSDocumentRevisionsDebugMode YES, …).
                if arg.hasPrefix("-NS") || arg.hasPrefix("-Apple") { i += 1 }
            } else {
                model.loadImage(url: URL(fileURLWithPath: arg))
            }
            i += 1
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// Entry point. With `--cli IMAGE [-o OUT.pdf] [--template OL5375|T.pdf] [--contain]`
/// it builds the PDF without opening a window; otherwise it starts the app.
@main
enum Main {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.first == "--cli" else {
            // Read launch arguments ourselves (applyLaunchArguments) instead of AppKit
            // turning them into "open file" events, which stops SwiftUI opening the window.
            UserDefaults.standard.set(false, forKey: "NSTreatUnknownArgumentsAsOpen")
            LabelMakerApp.main()
            return
        }
        exit(runCLI(Array(args.dropFirst())))
    }

    static func runCLI(_ args: [String]) -> Int32 {
        var image: String?, out: String?, templatePath: String?, fit = FitMode.stretch
        var i = 0
        while i < args.count {
            switch args[i] {
            case "-o": i += 1; out = args[safe: i]
            case "--template": i += 1; templatePath = args[safe: i]
            case "--contain": fit = .contain
            default: image = args[i]
            }
            i += 1
        }
        guard let image else {
            FileHandle.standardError.write("usage: LabelMaker --cli IMAGE [-o OUT.pdf] [--template \(LabelTemplate.bundledNames.joined(separator: "|"))|T.pdf] [--contain]\n".data(using: .utf8)!)
            return 2
        }
        do {
            // --template takes a built-in name (e.g. OL5375) or a path to a template PDF.
            let template = try templatePath.map(LabelTemplate.resolve) ?? LabelTemplate.bundled()
            let url = URL(fileURLWithPath: image)
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                FileHandle.standardError.write("cannot read image \(image)\n".data(using: .utf8)!)
                return 1
            }
            let outURL = URL(fileURLWithPath: out ?? "\(template.name)-\(url.deletingPathExtension().lastPathComponent).pdf")
            try LabelRenderer.pdf(image: cg, template: template, fit: fit).write(to: outURL)
            let s = template.labelSize
            print(String(format: "%@: %d labels, %.3fx%.3f in, corner radius %.1fpt",
                         outURL.path, template.labels.count, s.width / 72, s.height / 72, template.cornerRadius))
            return 0
        } catch {
            FileHandle.standardError.write("\(error.localizedDescription)\n".data(using: .utf8)!)
            return 1
        }
    }
}

private extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

struct LabelMakerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        WindowGroup("Label Maker") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 820, minHeight: 600)
                // Images dropped on the Dock icon, or opened with "Open With › Label Maker".
                .onOpenURL { url in model.loadImage(url: url) }
        }
        .handlesExternalEvents(matching: ["*"])   // reuse the open window, don't add another
        .commands {
            CommandGroup(replacing: .pasteboard) {
                Button("Paste Image") { model.pasteFromClipboard() }
                    .keyboardShortcut("v")
            }
            CommandGroup(replacing: .newItem) {
                Button("Open Image…") { model.openImage() }
                    .keyboardShortcut("o")
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save PDF…") { model.savePDF() }
                    .keyboardShortcut("s")
                    .disabled(model.pdfData == nil)
            }
            CommandGroup(replacing: .printItem) {
                Button("Print…") { model.printPDF() }
                    .keyboardShortcut("p")
                    .disabled(model.pdfData == nil)
            }
        }
    }
}
