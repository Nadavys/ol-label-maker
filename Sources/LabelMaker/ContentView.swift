import PDFKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var dropTargeted = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 300)
                .padding(20)
            Divider()
            preview
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            imageWell

            HStack {
                Button("Paste") { model.pasteFromClipboard() }
                Button("Open…") { model.openImage() }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Fit").font(.headline)
                Picker("Fit", selection: $model.fit) {
                    ForEach(FitMode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Template").font(.headline)
                Picker("Template", selection: templateSelection) {
                    ForEach(LabelTemplate.bundledNames, id: \.self) { Text($0).tag($0) }
                    if let t = model.template, !t.isBundled {
                        Text(t.name).tag(t.name)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Button("Choose PDF…") { model.chooseTemplate() }
            }

            VStack(alignment: .leading, spacing: 4) {
                ForEach(model.details, id: \.self) { Text($0) }
                if let warning = model.ratioWarning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                if let message = model.message {
                    Label(message, systemImage: "xmark.octagon").foregroundStyle(.red)
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            Spacer()

            HStack {
                Button {
                    model.savePDF()
                } label: {
                    Label("Save PDF…", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    model.printPDF()
                } label: {
                    Label("Print…", systemImage: "printer")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
            .disabled(model.pdfData == nil)

            Text("Print at Actual size (100%), not Fit to page.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Selecting a built-in name loads it; the custom entry (a chosen PDF) just stays selected.
    private var templateSelection: Binding<String> {
        Binding(
            get: { model.template?.name ?? "" },
            set: { name in
                if LabelTemplate.bundledNames.contains(name), name != model.template?.name {
                    model.useBundledTemplate(name)
                }
            })
    }

    private var imageWell: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(dropTargeted ? Color.accentColor : Color.secondary.opacity(0.4),
                              style: StrokeStyle(lineWidth: 1.5, dash: model.image == nil ? [6] : []))
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor)))
            if let img = model.image {
                Image(decorative: img, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(8)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle").font(.largeTitle)
                    Text("Paste a \(model.idealShape) PNG or JPG (⌘V)\nor drop it here")
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(.secondary)
            }
        }
        .frame(height: 180)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            model.loadImage(url: url)
            return true
        } isTargeted: { dropTargeted = $0 }
    }

    // MARK: Preview

    @ViewBuilder private var preview: some View {
        if let data = model.pdfData {
            PDFPreview(data: data)
        } else {
            VStack {
                Image(systemName: "doc.richtext").font(.system(size: 48))
                Text("The label sheet preview appears here.")
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct PDFPreview: NSViewRepresentable {
    let data: Data

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePage
        view.backgroundColor = .underPageBackgroundColor
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        view.document = PDFDocument(data: data)
        view.autoScales = true
    }
}
