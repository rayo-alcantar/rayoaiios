import SwiftUI
import RayoCore
import UniformTypeIdentifiers

struct DocumentReader: View {
    let attach: (Media) -> Void
    @AppStorage("model") private var model = Gemini.models[0]
    @AppStorage("consent") private var consent = false
    @State private var file: Media?
    @State private var selecting = false
    @State private var document: AccessibleDocument?
    @State private var work: Task<Void, Never>?
    @State private var failed = false
    @State private var exporting = false
    @State private var output: PDFExport?

    var body: some View {
        List {
            Text("Gemini recibirá el PDF para identificar títulos, tablas y figuras. Verifica las cifras y el texto con el original.")
            if !consent { Text("Autoriza el envío en Ajustes.") }
            if work == nil {
                Button("Seleccionar PDF") { selecting = true }
                if let file {
                    Button("Analizar con Gemini") { work = Task { await analyze(file) } }
                        .disabled(!consent)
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
            document = nil
            guard url.startAccessingSecurityScopedResource() else { failed = true; return }
            defer { url.stopAccessingSecurityScopedResource() }
            do {
                guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 100_000_000 else {
                    throw Gemini.Failure.tooLarge
                }
                file = Media(try Data(contentsOf: url), mimeType: "application/pdf")
            } catch { failed = true }
        }
        .fileExporter(isPresented: $exporting, document: output, contentType: .pdf,
                      defaultFilename: "RayoAI") { result in
            if case .failure = result { failed = true }
            output = nil
        }
        .onDisappear { work?.cancel() }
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
            let turn = try await Gemini.send(key: Credential.read(), model: model, detail: .extensive,
                language: Locale.preferredLanguages.first ?? "es", history: [],
                question: AccessibleDocument.instruction, media: [file])
            try Task.checkCancellation()
            document = try AccessibleDocument.parse(turn.answer)
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Resultado disponible"))
        } catch { failed = !Task.isCancelled }
    }
}
