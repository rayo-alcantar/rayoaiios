import RayoCore
import UniformTypeIdentifiers
import SwiftUI
import PhotosUI
import Vision
import PDFKit
import AVFoundation

struct Tools: View {
    let attach: (Media) -> Void
    @State private var showCamera = false
    @State private var scanning = false
    @State private var photo: PhotosPickerItem?
    @State private var pdf = false
    @State private var exporting = false
    @State private var document: PDFExport?
    @AppStorage("consent") private var consent = false
    @AppStorage("model") private var model = Gemini.models[0]
    @State private var original: String?
    @State private var review: Task<Void, Never>?
    @State private var output = ""
    @State private var error: String?
    @State private var processing = false
    @State private var recording: AVAudioRecorder?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            List {
                NavigationLink("RayoAI Live") { LiveView() }.disabled(recording != nil)
                NavigationLink("Modo proactivo") { Monitoring() }.disabled(recording != nil)
                Section(header: SectionTitle("Código QR")) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Escanear con la cámara") {
                            Task {
                                guard await AVCaptureDevice.requestAccess(for: .video) else { fail(); return }
                                if QRScanner.available { scanning = true }
                                else { showCamera = true }
                            }
                        }.frame(minHeight: 44)
                    }
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label("Leer QR de una imagen", systemImage: "qrcode").frame(minHeight: 44)
                    }
                    .onChange(of: photo) { _, item in
                        guard let item else { return }
                        Task {
                            defer { photo = nil }
                            guard let bytes = try? await item.loadTransferable(type: Data.self) else {
                                fail()
                                return
                            }
                            scan(bytes)
                        }
                    }
                }
                NavigationLink("Video por enlace") {
                    Form { VideoImport(attach: attach) }.navigationTitle("Video por enlace")
                }
                Section(header: SectionTitle("PDF")) {
                    NavigationLink("PDF accesible") { DocumentReader(attach: attach) }
                    Button("Extraer texto del PDF") { pdf = true }.frame(minHeight: 44)
                }
                Section(header: SectionTitle("Audio")) {
                    if recording == nil {
                        Button { Task { await startRecording() } } label: {
                            Label("Grabar audio", systemImage: "mic.fill")
                                .foregroundStyle(Color(uiColor: .label)).frame(minHeight: 44)
                        }
                    } else {
                        Button("Detener y adjuntar") { endRecording(send: true) }.frame(minHeight: 44)
                        Button("Descartar", role: .destructive) { endRecording(send: false) }.frame(minHeight: 44)
                    }
                }
                if processing { ProgressView("Procesando…") }
                if let error { Text(error) }
                if !output.isEmpty {
                    Section(header: SectionTitle("Resultado")) {
                        Text(output).textSelection(.enabled)
                        if let original {
                            Button("Restaurar original") {
                                output = original
                                self.original = nil
                                error = nil
                            }
                        } else if consent && output.count <= 12_000 {
                            Button("Revisar texto con Gemini") {
                                review = Task { await correct() }
                            }.disabled(review != nil)
                        }
                        if review != nil {
                            Button("Cancelar") { review?.cancel() }
                        }
                        ShareLink(item: output) { Label("Compartir", systemImage: "square.and.arrow.up") }
                        Button("Adjuntar a la conversación") {
                            attach(Media(Data(output.utf8), mimeType: "text/plain"))
                        }.frame(minHeight: 44)
                        Button("Guardar como PDF") {
                            document = PDFExport(text: output)
                            exporting = true
                        }.frame(minHeight: 44)
                        Button("Borrar resultado") { output = ""; original = nil; review?.cancel() }.frame(minHeight: 44)
                    }
                }
            }
            .disabled(processing)
            .readableTabContent()
            .navigationTitle("Herramientas")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $scanning) {
                NavigationStack {
                    QRScanner { code in
                        scanning = false
                        if let code {
                            original = nil
                            output = code
                            error = nil
                            UIAccessibility.post(notification: .announcement, argument: code)
                        } else { fail() }
                    }
                    .navigationTitle("Código QR")
                    .toolbar { Button("Cerrar") { scanning = false } }
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                Camera { image in
                    showCamera = false
                    if let data = image?.jpegData(compressionQuality: 1) { scan(data) }
                }
            }
            .fileExporter(isPresented: $exporting, document: document, contentType: .pdf,
                          defaultFilename: "RayoAI") { result in
                if case .failure = result { fail() }
                document = nil
            }
            .fileImporter(isPresented: $pdf, allowedContentTypes: [.pdf]) { result in
                guard let url = try? result.get() else { return }
                process {
                    guard url.startAccessingSecurityScopedResource() else { return nil }
                    defer { url.stopAccessingSecurityScopedResource() }
                    guard let doc = PDFDocument(url: url), !doc.isLocked else { return nil }
                    return (0..<doc.pageCount).compactMap { index -> String? in
                        guard let page = doc.page(at: index) else { return nil }
                        if let text = page.string, OCRReview.hasText(text) {
                            return text
                        }
                        return autoreleasepool {
                            let image = page.thumbnail(of: CGSize(width: 1800, height: 2400), for: .mediaBox)
                            guard let cg = image.cgImage else { return nil }
                            let request = VNRecognizeTextRequest()
                            request.automaticallyDetectsLanguage = true
                            try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
                            return request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                        }
                    }.joined(separator: "\n\n")
                }
            }
            .onDisappear { endRecording(send: false); review?.cancel() }
            .onChange(of: phase) { _, value in
                if value == .background { endRecording(send: false) }
            }
        }
    }

    @MainActor private func correct() async {
        defer { review = nil }
        let source = output
        do {
            let turn = try await Gemini.send(key: Credential.read(), model: model, detail: .medium,
                language: Locale.preferredLanguages.first ?? "es", history: [],
                question: OCRReview.prompt(for: source), media: [])
            guard !Task.isCancelled, output == source, consent else { return }
            let result = OCRReview.apply(source, response: turn.answer)
            original = source
            output = result.text
            error = result.needsReview ? String(localized: "Hay fragmentos sin verificar. Compara con el original.") : nil
            UIAccessibility.post(notification: .announcement, argument: error ?? String(localized: "Resultado disponible"))
        } catch { if !Task.isCancelled { fail() } }
    }

    private func scan(_ data: Data) {
        process {
            let request = VNDetectBarcodesRequest()
            request.symbologies = [.qr]
            try? VNImageRequestHandler(data: data, options: [:]).perform([request])
            return request.results?.compactMap(\.payloadStringValue).joined(separator: "\n")
        }
    }

    private func process(_ work: @escaping @Sendable () -> String?) {
        output = ""
        original = nil
        review?.cancel()
        error = nil
        processing = true
        Task {
            defer { processing = false }
            guard let result = await Task.detached(priority: .userInitiated, operation: work).value,
                  !result.isEmpty else { fail(); return }
            output = result
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Resultado disponible"))
        }
    }

    private func fail() {
        error = String(localized: "No se pudo leer el contenido. Revisa el archivo o los permisos.")
        UIAccessibility.post(notification: .announcement, argument: error)
    }

    @MainActor private func startRecording() async {
        processing = true
        defer { processing = false }
        guard await AVAudioApplication.requestRecordPermission() else { fail(); return }
        let session = AVAudioSession.sharedInstance()
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".m4a")
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64000
            ])
            guard recorder.prepareToRecord() else { throw CocoaError(.fileWriteUnknown) }
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
            guard recorder.record(forDuration: 600) else { throw CocoaError(.fileWriteUnknown) }
            recording = recorder
            error = nil
        } catch {
            try? FileManager.default.removeItem(at: url)
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            fail()
        }
    }

    private func endRecording(send: Bool) {
        guard let recorder = recording else { return }
        recorder.stop()
        recording = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        defer { try? FileManager.default.removeItem(at: recorder.url) }
        if send {
            guard let data = try? Data(contentsOf: recorder.url) else { fail(); return }
            attach(Media(data, mimeType: "audio/mp4"))
        }
    }
}
