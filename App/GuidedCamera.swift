import SwiftUI
import PhotosUI
import AVFoundation
import Vision
import RayoCore

private enum Portrait {
    static func render(_ data: Data, style: Int, custom: Data?) throws -> UIImage {
        guard let image = CIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        try VNImageRequestHandler(ciImage: image, options: [:]).perform([request])
        guard let pixel = request.results?.first?.pixelBuffer else { throw CocoaError(.fileReadCorruptFile) }
        let raw = CIImage(cvPixelBuffer: pixel)
        let mask = raw.transformed(by: .init(scaleX: image.extent.width / raw.extent.width,
                                             y: image.extent.height / raw.extent.height))
        let colors: [UInt32] = [0xffffff, 0x4169e1, 0x36454f, 0x007f5f, 0xeadbc8, 0x800020, 0xb2ebf2]
        let background: CIImage
        if style == 1 {
            background = image.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: ["inputRadius": 18])
        } else if style == 9 {
            guard let custom, let picture = CIImage(data: custom, options: [.applyOrientationProperty: true]) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let scale = max(image.extent.width / picture.extent.width, image.extent.height / picture.extent.height)
            let scaled = picture.transformed(by: .init(scaleX: scale, y: scale))
            background = scaled.transformed(by: .init(translationX: image.extent.midX - scaled.extent.midX,
                                                       y: image.extent.midY - scaled.extent.midY))
        } else {
            let color = colors[style - 2]
            background = CIImage(color: CIColor(red: CGFloat(color >> 16) / 255,
                                               green: CGFloat((color >> 8) & 255) / 255,
                                               blue: CGFloat(color & 255) / 255))
        }
        let composite = image.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputMaskImageKey: mask, kCIInputBackgroundImageKey: background.cropped(to: image.extent)
        ])
        guard let cg = CIContext().createCGImage(composite, from: image.extent) else { throw CocoaError(.fileReadCorruptFile) }
        return UIImage(cgImage: cg)
    }
}

struct GuidedCamera: View {
    let finish: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var source: FrameSource?
    @State private var generation = UUID()
    @State private var front = false
    @State private var auto = false
    @State private var light = false
    @State private var framing = Framing()
    @State private var latest: Data?
    @State private var status = ""
    @State private var style = 0
    @State private var picture: PhotosPickerItem?
    @State private var custom: Data?
    @State private var processing = false
    @State private var speech = AVSpeechSynthesizer()

    var body: some View {
        NavigationStack {
            Form {
                if let latest, let frame = UIImage(data: latest) {
                    Image(uiImage: frame).resizable().scaledToFit().frame(maxHeight: 290).accessibilityHidden(true)
                }
                Text(status)
                Button("Tomar fotografía") { capture() }
                    .frame(minHeight: 44).disabled(latest == nil || (style == 9 && custom == nil))
                Toggle("Cámara frontal", isOn: $front)
                if !front {
                    Toggle("Linterna", isOn: $light).onChange(of: light) { _, value in source?.light(value) }
                }
                Toggle("Captura automática al centrar el rostro", isOn: $auto)
                Picker("Fondo", selection: $style) {
                    Text("Sin fondo").tag(0)
                    Text("Retrato por software").tag(1)
                    Text("Blanco").tag(2)
                    Text("Azul rey").tag(3)
                    Text("Gris carbón").tag(4)
                    Text("Verde esmeralda").tag(5)
                    Text("Beige cálido").tag(6)
                    Text("Borgoña").tag(7)
                    Text("Cian suave").tag(8)
                    Text("Fondo personalizado").tag(9)
                }
                if style == 9 {
                    PhotosPicker("Cargar imagen", selection: $picture, matching: .images)
                        .onChange(of: picture) { _, value in
                            Task { custom = try? await value?.loadTransferable(type: Data.self) }
                        }
                }
            }
            .disabled(processing)
            .navigationTitle("Cámara guiada")
            .toolbar { Button("Cancelar") { dismiss() } }
            .task(id: front) { await begin() }
            .onDisappear { stop() }
            .onChange(of: phase) { _, value in if value == .background { stop(); dismiss() } }
        }
    }

    private func stop() {
        generation = UUID()
        source?.stop()
        source = nil
        speech.stopSpeaking(at: .immediate)
    }

    @MainActor private func begin() async {
        stop()
        light = false
        latest = nil
        framing = Framing()
        let token = generation
        guard await AVCaptureDevice.requestAccess(for: .video), !Task.isCancelled else {
            status = String(localized: "Revisa el permiso de cámara.")
            return
        }
        let camera = FrameSource(interval: 0.4, front: front) { data in
            let request = VNDetectFaceRectanglesRequest()
            try? VNImageRequestHandler(data: data, options: [:]).perform([request])
            let centers = request.results?.map { Double($0.boundingBox.midX) } ?? []
            Task { @MainActor in
                guard token == generation, !processing else { return }
                latest = data
                let message: String
                switch framing.evaluate(centers: centers) {
                case .left: message = String(localized: "Rostro a la izquierda")
                case .right: message = String(localized: "Rostro a la derecha")
                case .center: message = String(localized: "Rostro al centro")
                case .absent: message = String(localized: "No se detecta ningún rostro")
                case .multiple(let count): message = String(localized: "Rostros detectados: \(count)")
                }
                if message != status {
                    status = message
                    if UIAccessibility.isVoiceOverRunning {
                        UIAccessibility.post(notification: .announcement, argument: message)
                    } else {
                        speech.stopSpeaking(at: .immediate)
                        speech.speak(AVSpeechUtterance(string: message))
                    }
                }
                if auto && framing.stable >= 3 && (style != 9 || custom != nil) { capture() }
            }
        }
        do { try camera.start(); source = camera }
        catch { status = String(localized: "Revisa el permiso de cámara.") }
    }

    private func capture() {
        guard !processing, let latest else { return }
        processing = true
        let token = generation
        let effect = style
        let background = custom
        Task {
            let image = await Task.detached {
                effect == 0 ? UIImage(data: latest) : try? Portrait.render(latest, style: effect, custom: background)
            }.value
            guard generation == token else { return }
            processing = false
            guard let image else { auto = false; status = String(localized: "No se pudo leer la imagen."); return }
            stop()
            finish(image)
            dismiss()
        }
    }
}
