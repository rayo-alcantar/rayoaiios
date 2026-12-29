import SwiftUI
import AVFoundation
import RayoCore

@MainActor
final class LiveSession: ObservableObject {
    @Published var active = false
    @Published var ready = false
    @Published var talking = false
    @Published var transcript = ""
    @Published var failure = false
    private var socket: URLSessionWebSocketTask?
    private var audio: LiveAudio?
    private var camera: FrameSource?
    private var task: Task<Void, Never>?
    private let session = URLSession(configuration: .ephemeral)
    private var manual = false
    private var sendError: URLError?
    private var mediaID = UUID()

    func start(_ config: LiveConfig, video: Bool) {
        guard !active else { return }
        active = true
        manual = config.manual
        transcript = ""
        failure = false
        task = Task {
            do {
                let key = try Credential.read()
                guard !key.isEmpty, await AVAudioApplication.requestRecordPermission() else {
                    throw Gemini.Failure.missingKey
                }
                if video {
                    guard await AVCaptureDevice.requestAccess(for: .video) else { throw CocoaError(.userCancelled) }
                }
                try Task.checkCancellation()
                var request = URLRequest(url: URL(string: "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent")!)
                request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
                var handle: String?
                var reconnect = LiveReconnect()
                while !Task.isCancelled {
                    do {
                        sendError = nil
                        let connection = session.webSocketTask(with: request)
                        socket = connection
                        connection.resume()
                        try await connection.send(.string(String(decoding: try config.setup(handle: handle), as: UTF8.self)))
                        receiveLoop: while !Task.isCancelled {
                            let data: Data
                            switch try await connection.receive() {
                            case .data(let bytes): data = bytes
                            case .string(let text): data = Data(text.utf8)
                            @unknown default: continue
                            }
                            try Task.checkCancellation()
                            for event in try LiveEvent.decode(data) {
                                switch event {
                                case .ready:
                                    try beginMedia(config, video: video)
                                    if handle == nil {
                                        send(#"{"clientContent":{"turns":[{"role":"user","parts":[{"text":"Greet me briefly as RayoAI Live."}]}],"turnComplete":true}}"#)
                                    }
                                case .audio(let bytes): reconnect.receivedContent(); audio?.play(bytes)
                                case .interrupted: audio?.interrupt()
                                case .transcript(let text): reconnect.receivedContent(); transcript += text
                                case .resume(let value): handle = value
                                case .reconnect:
                                    close()
                                    break receiveLoop
                                case .rejected: throw Gemini.Failure.empty
                                }
                            }
                        }
                    } catch {
                        try Task.checkCancellation()
                        let code = sendError?.code ?? (error as? URLError)?.code
                        close()
                        guard let code, let delay = reconnect.delay(for: code, cancelled: Task.isCancelled) else {
                            throw error
                        }
                        UIAccessibility.post(notification: .announcement, argument: String(localized: "Reconectando…"))
                        try await Task.sleep(for: delay)
                    }
                }
            } catch {
                if !Task.isCancelled { failure = true; stop() }
            }
        }
    }

    private func beginMedia(_ config: LiveConfig, video: Bool) throws {
        guard !ready else { return }
        let token = mediaID
        let sound = LiveAudio()
        audio = sound
        try sound.start { [weak self] bytes in
            Task { @MainActor in self?.stream(bytes, video: false, token: token) }
        }
        if video {
            let frames = FrameSource(interval: config.interval) { [weak self] bytes in
                Task { @MainActor in self?.stream(bytes, video: true, token: token) }
            }
            camera = frames
            try frames.start()
        }
        ready = true
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Live conectado"))
    }

    private func stream(_ bytes: Data, video: Bool, token: UUID) {
        guard token == mediaID, ready, video || !manual || talking,
              let data = try? LiveConfig.input(bytes, video: video) else { return }
        send(String(decoding: data, as: UTF8.self))
    }

    private func send(_ message: String) {
        socket?.send(.string(message)) { [weak self, weak connection = socket] error in
            guard error != nil else { return }
            Task { @MainActor in
                guard let self, let connection, connection === self.socket else { return }
                self.sendError = error as? URLError
                connection.cancel(with: .goingAway, reason: nil)
            }
        }
    }

    func toggleTalk() {
        talking.toggle()
        if talking { audio?.interrupt() }
        send(talking ? #"{"realtimeInput":{"activityStart":{}}}"# : #"{"realtimeInput":{"activityEnd":{}}}"#)
    }

    private func close() {
        mediaID = UUID()
        ready = false
        talking = false
        camera?.stop()
        camera = nil
        audio?.stop()
        audio = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }

    func stop() {
        task?.cancel()
        task = nil
        close()
        active = false
    }
}

struct LiveView: View {
    @StateObject private var session = LiveSession()
    @Environment(\.scenePhase) private var phase
    @AppStorage("consent") private var consent = false
    @AppStorage("voice") private var voice = "Kore"
    @AppStorage("thinking") private var thinking = ""
    @AppStorage("manual") private var manual = false
    @AppStorage("sensitive") private var sensitive = true
    @AppStorage("interval") private var interval = 1.0
    @State private var video = false

    var body: some View {
        Form {
            Section(header: SectionTitle("Gemini Live")) {
                Text("Al conectar se envía audio a Google. Si activas la cámara también se envían imágenes periódicamente. Al salir se detiene la sesión.")
                Toggle("Usar cámara", isOn: $video)
                if video { Stepper("Intervalo en segundos: \(Int(interval))", value: $interval, in: 1...10) }
                Picker("Voz", selection: $voice) {
                    ForEach(LiveConfig.voices, id: \.self) { Text($0) }
                }
                Picker("Razonamiento", selection: $thinking) {
                    Text("Rápido").tag("")
                    Text("Bajo").tag("LOW")
                    Text("Medio").tag("MEDIUM")
                    Text("Alto").tag("HIGH")
                }
                Toggle("Pulsar para hablar", isOn: $manual)
                if !manual { Toggle("Alta sensibilidad", isOn: $sensitive) }
            }.disabled(session.active)
            if !consent { Text("Autoriza el envío en Ajustes.") }
            if session.active {
                if !session.ready { ProgressView("Conectando…") }
                if manual && session.ready {
                    Button(session.talking ? "Terminar de hablar" : "Hablar") { session.toggleTalk() }.frame(minHeight: 44)
                }
                Button("Desconectar", role: .destructive) { session.stop() }.frame(minHeight: 44)
            } else {
                Button("Conectar") {
                    var config = LiveConfig()
                    config.voice = voice
                    config.thinking = thinking
                    config.manual = manual
                    config.sensitive = sensitive
                    config.interval = interval
                    config.language = Locale.preferredLanguages.first ?? "es"
                    session.start(config, video: video)
                }.disabled(!consent).frame(minHeight: 44)
            }
            if session.failure { Text("No se pudo mantener la conexión. Revisa permisos, clave y red.") }
            if !session.transcript.isEmpty { Text(session.transcript).textSelection(.enabled) }
        }
        .navigationTitle("RayoAI Live")
        .onDisappear { session.stop() }
        .onChange(of: phase) { _, state in if state == .background { session.stop() } }
        .onChange(of: consent) { _, allowed in if !allowed { session.stop() } }
    }
}
