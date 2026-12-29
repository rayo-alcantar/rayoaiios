import SwiftUI
import AVFoundation
import Speech
import RayoCore

struct DictationView: View {
    let draft: String
    let finish: (String, Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @AppStorage("model") private var model = Gemini.models[0]
    @AppStorage("consent") private var consent = false
    @State private var recorder: AVAudioRecorder?
    @State private var job: Task<Void, Never>?
    @State private var timeout: Task<Void, Never>?
    @State private var status = ""
    @State private var token = UUID()

    var body: some View {
        NavigationStack {
            Form {
                Text("Al transcribir se envía el audio a Gemini. Si falla, RayoAI intenta reconocerlo en el dispositivo.")
                if !status.isEmpty { Text(status) }
                if AVAudioApplication.shared.recordPermission == .denied {
                    Button("Abrir ajustes de iOS") { openSystemSettings() }.frame(minHeight: 44)
                }
                if job != nil {
                    ProgressView("Procesando…")
                } else if recorder != nil {
                    Button("Transcribir y enviar") { transcribe(send: true) }.frame(minHeight: 44)
                    Button("Transcribir y revisar") { transcribe(send: false) }.frame(minHeight: 44)
                } else {
                    Button("Grabar audio") {
                        let id = token
                        job = Task { await record(id) }
                    }.disabled(!consent).frame(minHeight: 44)
                }
            }
            .navigationTitle("Dictar mensaje")
            .toolbar { Button("Cancelar") { stop(); dismiss() } }
        }
        .onDisappear { stop() }
        .onChange(of: consent) { _, allowed in if !allowed { stop(); dismiss() } }
        .onChange(of: phase) { _, state in if state == .background { stop(); dismiss() } }
    }

    @MainActor private func record(_ id: UUID) async {
        defer { job = nil }
        guard await AVAudioApplication.requestRecordPermission(), id == token, !Task.isCancelled else {
            notify(String(localized: "Revisa el permiso de micrófono."))
            return
        }
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".wav")
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            let mic = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000,
                AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false
            ])
            guard mic.prepareToRecord() else { throw CocoaError(.fileWriteUnknown) }
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
            guard mic.record(forDuration: 60) else { throw CocoaError(.fileWriteUnknown) }
            recorder = mic
            notify(String(localized: "Grabando. Máximo 60 segundos."))
            timeout = Task {
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
                if id == token && recorder != nil { transcribe(send: false) }
            }
        } catch {
            try? FileManager.default.removeItem(at: url)
            deactivate()
            notify(String(localized: "Revisa el permiso de micrófono."))
        }
    }

    private func transcribe(send: Bool) {
        guard let recorder else { return }
        timeout?.cancel()
        recorder.stop()
        self.recorder = nil
        deactivate()
        let url = recorder.url
        let id = token
        notify(String(localized: "Transcribiendo…"))
        job = Task { @MainActor in
            defer {
                try? FileManager.default.removeItem(at: url)
                job = nil
            }
            do {
                guard consent, id == token else { return }
                let text: String
                do {
                    let audio = Media(try Data(contentsOf: url), mimeType: "audio/wav")
                    let turn = try await Gemini.send(key: Credential.read(), model: model, detail: .medium,
                        language: Locale.preferredLanguages.first ?? "es", history: [],
                        question: Dictation.instruction, media: [audio])
                    text = turn.answer
                } catch {
                    try Task.checkCancellation()
                    text = try await localTranscript(url)
                }
                try Task.checkCancellation()
                guard id == token, consent else { return }
                let combined = try Dictation.combine(draft: draft, transcript: text)
                finish(combined, send)
                dismiss()
            } catch {
                if !Task.isCancelled { notify(String(localized: "No se pudo transcribir. Inténtalo de nuevo.")) }
            }
        }
    }

    private func localTranscript(_ url: URL) async throws -> String {
        let allowed = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        try Task.checkCancellation()
        guard allowed, let recognizer = SFSpeechRecognizer(), recognizer.supportsOnDeviceRecognition else {
            throw Gemini.Failure.empty
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        let stream = AsyncThrowingStream<String, Error> { continuation in
            let recognition = recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    continuation.yield(result.bestTranscription.formattedString)
                    continuation.finish()
                } else if let error { continuation.finish(throwing: error) }
            }
            continuation.onTermination = { _ in recognition.cancel() }
        }
        for try await value in stream { return value }
        throw Gemini.Failure.empty
    }

    private func notify(_ text: String) {
        status = text
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    private func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func stop() {
        token = UUID()
        timeout?.cancel()
        job?.cancel()
        if let recorder {
            recorder.stop()
            try? FileManager.default.removeItem(at: recorder.url)
            self.recorder = nil
            deactivate()
        }
    }
}
