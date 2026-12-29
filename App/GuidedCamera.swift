import AVFoundation
import PhotosUI
import RayoCore
import SwiftUI
import Vision

private enum Portrait {
  static func render(_ data: Data, style: Int, custom: Data?) throws -> UIImage {
    guard let image = CIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
    let request = VNGeneratePersonSegmentationRequest()
    request.qualityLevel = .accurate
    request.outputPixelFormat = kCVPixelFormatType_OneComponent8
    try VNImageRequestHandler(ciImage: image, options: [:]).perform([request])
    guard let pixel = request.results?.first?.pixelBuffer else {
      throw CocoaError(.fileReadCorruptFile)
    }
    let raw = CIImage(cvPixelBuffer: pixel)
    let mask = raw.transformed(
      by: .init(
        scaleX: image.extent.width / raw.extent.width,
        y: image.extent.height / raw.extent.height))
    let colors: [UInt32] = [0xffffff, 0x4169e1, 0x36454f, 0x007f5f, 0xeadbc8, 0x800020, 0xb2ebf2]
    let background: CIImage
    if style == 1 {
      background = image.clampedToExtent().applyingFilter(
        "CIGaussianBlur", parameters: ["inputRadius": 18])
    } else if style == 9 {
      guard let custom,
        let picture = CIImage(data: custom, options: [.applyOrientationProperty: true])
      else {
        throw CocoaError(.fileReadCorruptFile)
      }
      let scale = max(
        image.extent.width / picture.extent.width, image.extent.height / picture.extent.height)
      let scaled = picture.transformed(by: .init(scaleX: scale, y: scale))
      background = scaled.transformed(
        by: .init(
          translationX: image.extent.midX - scaled.extent.midX,
          y: image.extent.midY - scaled.extent.midY))
    } else {
      let color = colors[style - 2]
      background = CIImage(
        color: CIColor(
          red: CGFloat(color >> 16) / 255,
          green: CGFloat((color >> 8) & 255) / 255,
          blue: CGFloat(color & 255) / 255))
    }
    let composite = image.applyingFilter(
      "CIBlendWithMask",
      parameters: [
        kCIInputMaskImageKey: mask,
        kCIInputBackgroundImageKey: background.cropped(to: image.extent),
      ])
    guard let cg = CIContext().createCGImage(composite, from: image.extent) else {
      throw CocoaError(.fileReadCorruptFile)
    }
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
  @State private var light = AVCaptureDevice.TorchMode.off
  @State private var delay = 0
  @State private var timer = CaptureTimer()
  @State private var countdown: Task<Void, Never>?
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
          Image(uiImage: frame).resizable().scaledToFit().frame(maxHeight: 290).accessibilityHidden(
            true)
        }
        if let remaining = timer.remaining {
          Text("Capturando en \(remaining)").font(.title)
          Button("Cancelar temporizador") { cancelTimer() }.frame(minHeight: 44)
        } else {
          Text(status)
          Button("Tomar fotografía") { schedule() }
            .frame(minHeight: 44).disabled(latest == nil || (style == 9 && custom == nil))
        }
        cameraSettings.disabled(timer.remaining != nil)
      }
      .disabled(processing)
      .navigationTitle("Cámara guiada")
      .toolbar {
        Button("Cancelar") {
          stop()
          dismiss()
        }
      }
      .task(id: front) { await begin() }
      .onDisappear { stop() }
      .onChange(of: phase) { _, value in
        if value == .background {
          stop()
          dismiss()
        }
      }
    }
  }

  @ViewBuilder private var cameraSettings: some View {
    Toggle("Cámara frontal", isOn: $front)
    if !front {
      Picker("Linterna", selection: $light) {
        Text("Apagada").tag(AVCaptureDevice.TorchMode.off)
        Text("Encendida").tag(AVCaptureDevice.TorchMode.on)
        Text("Automática").tag(AVCaptureDevice.TorchMode.auto)
      }.onChange(of: light) { _, value in source?.light(value) }
    }
    Toggle("Captura automática al centrar el rostro", isOn: $auto)
      .onChange(of: auto) { _, enabled in
        framing = Framing()
        if enabled { delay = 0 }
      }
    Picker("Temporizador", selection: $delay) {
      Text("Temporizador desactivado").tag(0)
      ForEach(CaptureTimer.durations.dropFirst(), id: \.self) { seconds in
        Text("\(seconds) segundos").tag(seconds)
      }
    }.disabled(auto)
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

  private func schedule() {
    timer.start(seconds: delay, automatic: auto)
    guard timer.remaining != nil else {
      capture()
      return
    }
    speech.stopSpeaking(at: .immediate)
    countdown = Task { @MainActor in
      while let seconds = timer.remaining, seconds > 0 {
        let text = String(seconds)
        if UIAccessibility.isVoiceOverRunning {
          UIAccessibility.post(notification: .announcement, argument: text)
        } else {
          speech.speak(AVSpeechUtterance(string: text))
        }
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        guard !Task.isCancelled else { return }
        timer.tick()
      }
    }
  }

  private func cancelTimer() {
    countdown?.cancel()
    countdown = nil
    timer.cancel()
    speech.stopSpeaking(at: .immediate)
  }

  private func stop() {
    cancelTimer()
    generation = UUID()
    source?.stop()
    source = nil
    speech.stopSpeaking(at: .immediate)
  }

  @MainActor private func begin() async {
    stop()
    light = .off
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
        if timer.consumeFrame() {
          capture()
          return
        }
        guard timer.remaining == nil else { return }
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
    do {
      try camera.start()
      source = camera
    } catch { status = String(localized: "Revisa el permiso de cámara.") }
  }

  private func capture() {
    guard !processing, let latest else { return }
    processing = true
    let token = generation
    let effect = style
    let background = custom
    Task {
      let image = await Task.detached {
        effect == 0
          ? UIImage(data: latest) : try? Portrait.render(latest, style: effect, custom: background)
      }.value
      guard generation == token else { return }
      processing = false
      guard let image else {
        auto = false
        status = String(localized: "No se pudo leer la imagen.")
        return
      }
      stop()
      finish(image)
      dismiss()
    }
  }
}
