import SwiftUI
import PDFKit
import RayoCore
import UniformTypeIdentifiers

struct DocumentReader: View {
    let attach: (Media) -> Void
    @AppStorage("model") private var model = Gemini.models[0]
    @AppStorage("consent") private var consent = false
    @State private var file: Media?
    @State private var selecting = false
    @State private var progress: DocumentProgress?
    @State private var loading = false
    private var document: AccessibleDocument? { progress?.document }
    @State private var work: Task<Void, Never>?
    @State private var failed = false
    @State private var exporting = false
    @State private var output: PDFExport?

    var body: some View {
        List {
            Text("Gemini recibirá el PDF para identificar títulos, tablas y figuras. Verifica las cifras y el texto con el original.")
            if !consent { Text("Autoriza el envío en Ajustes.") }
            if let progress {
                ProgressView(value: Double(progress.completed), total: Double(progress.pageCount)) {
                    Text("Páginas procesadas: \(progress.completed) de \(progress.pageCount)")
                }
            }
            if loading {
                ProgressView("Procesando…")
            } else if work == nil {
                Button("Seleccionar PDF") { selecting = true }
                if let file {
                    if progress == nil || progress?.next != nil {
                        Button(progress == nil ? "Analizar con Gemini" : "Continuar análisis") {
                            work = Task { await analyze(file) }
                        }.disabled(!consent)
                    }
                    Button("Adjuntar a la conversación") { attach(file) }
                }
            } else {
                ProgressView("Procesando…")
                Button("Cancelar") { work?.cancel() }
            }
            if failed { Text("No se pudo leer el contenido. Revisa el archivo o los permisos.") }
            if let document {
                Section {
                    Text(document.titulo).font(.title2).accessibilityAddTraits(.isHeader)
                    if progress?.next != nil { Text("Resultado parcial") }
                    ShareLink(item: document.text) { Text("Compartir") }
                    Button("Guardar como PDF") {
                        output = PDFExport(text: document.text)
                        exporting = true
                    }
                }
                ForEach(document.elementos.indices, id: \.self) { index in
                    block(document.elementos[index])
                }
            }
        }
        .navigationTitle("PDF accesible")
        .fileImporter(isPresented: $selecting, allowedContentTypes: [.pdf]) { result in
            guard let url = try? result.get() else { return }
            failed = false
            file = nil
            progress = nil
            loading = true
            Task {
                defer { loading = false }
                do { file = try await FileImport.read(url) }
                catch { failed = true }
            }
        }
        .fileExporter(isPresented: $exporting, document: output, contentType: .pdf,
                      defaultFilename: "RayoAI") { result in
            if case .failure = result { failed = true }
            output = nil
        }
        .onDisappear { work?.cancel() }
        .onChange(of: consent) { _, allowed in if !allowed { work?.cancel() } }
    }

    @ViewBuilder private func block(_ item: AccessibleDocument.Element) -> some View {
        switch item.type {
        case "h2", "h3":
            Text(item.content ?? "").font(.headline).accessibilityAddTraits(.isHeader)
        case "img":
            Label(item.alt ?? "", systemImage: "photo")
        case "signature":
            LabeledContent("Firma", value: item.owner ?? "")
        default:
            let lines = item.lines
            ForEach(lines.indices, id: \.self) { row in Text(lines[row]).textSelection(.enabled) }
        }
    }

    @MainActor private func analyze(_ file: Media) async {
        defer { work = nil }
        failed = false
        do {
            let key = try Credential.read()
            let reader = PageReader()
            let count = try await reader.open(file.data)
            if progress == nil { progress = try DocumentProgress(pageCount: count) }
            while let range = progress?.next {
                try Task.checkCancellation()
                let fragment = try await reader.render(range)
                try Task.checkCancellation()
                guard consent else { return }
                let prompt = AccessibleDocument.instruction +
                    " This is the fragment covering pages \(range.lowerBound + 1) to \(range.upperBound) of \(count)."
                let turn = try await Gemini.send(key: key, model: model, detail: .extensive,
                    language: Locale.preferredLanguages.first ?? "es", history: [],
                    question: prompt, media: [fragment])
                try Task.checkCancellation()
                try progress?.accept(turn.answer, for: range)
            }
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Resultado disponible"))
        } catch { failed = !Task.isCancelled }
    }
}

private actor PageReader {
    private var source: PDFDocument?

    func open(_ data: Data) throws -> Int {
        guard let pdf = PDFDocument(data: data), !pdf.isLocked, pdf.allowsCopying,
              pdf.pageCount > 0 else { throw CocoaError(.fileReadNoPermission) }
        source = pdf
        return pdf.pageCount
    }

    func render(_ range: Range<Int>) throws -> Media {
        let fragment = PDFDocument()
        for index in range {
            try Task.checkCancellation()
            guard let page = source?.page(at: index)?.copy() as? PDFPage else {
                throw CocoaError(.fileReadCorruptFile)
            }
            fragment.insert(page, at: fragment.pageCount)
        }
        guard let data = fragment.dataRepresentation() else { throw CocoaError(.fileReadCorruptFile) }
        return Media(data, mimeType: "application/pdf")
    }
}
