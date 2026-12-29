import SwiftUI
import AVFoundation
import RayoCore

struct Monitoring: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("consent") private var consent = false
    @AppStorage("model") private var model = Gemini.models[0]
    @State private var profiles = AlertProfile.defaults
    @State private var selection = 0
    @State private var customName = ""
    @State private var objects: [PersonalObject] = []
    @State private var loaded = false
    private struct Preferences: Codable {
        let profiles: [AlertProfile]
        let objects: [PersonalObject]
    }
    @State private var frames: FrameSource?
    @State private var pending: Task<Void, Never>?
    @State private var generation = UUID()
    @State private var speaker = AVSpeechSynthesizer()
    @State private var result = ""
    @State private var failed = false
    @State private var starting = false
    @State private var last = Date.distantPast
    private var spanish: Bool { Locale.current.language.languageCode?.identifier == "es" }
    private var file: URL { URL.applicationSupportDirectory.appending(path: "alerts.json") }

    var body: some View {
        Form {
            Section {
                Text("Se enviarán imágenes a Gemini cada pocos segundos. Los avisos pueden fallar o llegar tarde. No uses este modo para decidir cuándo cruzar o si es seguro avanzar.")
                if frames != nil {
                    Button("Detener vigilancia", role: .destructive) { stop() }.frame(minHeight: 44)
                } else {
                    Button("Iniciar vigilancia") { Task { await start() } }
                        .disabled(!consent || starting || (profiles[selection].targets.isEmpty && profiles[selection].custom.isEmpty && profiles[selection].objects.isEmpty))
                        .frame(minHeight: 44)
                }
                if !consent { Text("Autoriza el envío en Ajustes.") }
                if failed { Text("Revisa los permisos, la clave de Gemini y la conexión.") }
                if !result.isEmpty { Text(result) }
            }
            Section(header: SectionTitle("Objetivos")) {
                Picker("Perfil", selection: $selection) {
                    Text("Calle y tránsito").tag(0)
                    Text("Hogar e interiores").tag(1)
                    Text("Transporte").tag(2)
                    ForEach(3..<profiles.count, id: \.self) { index in
                        Text(profiles[index].name ?? "").tag(index)
                    }
                }
                ForEach(Target.allCases, id: \.self) { target in
                    Toggle(target.name(spanish: spanish), isOn: Binding(
                        get: { profiles[selection].targets.contains(target) },
                        set: { enabled in
                            if enabled { profiles[selection].targets.insert(target) }
                            else { profiles[selection].targets.remove(target) }
                        }))
                }
                TextField("Objetos personales y rasgos distintivos", text: $profiles[selection].custom, axis: .vertical)
                ForEach(objects) { object in
                    Toggle(object.name, isOn: Binding(
                        get: { profiles[selection].objects.contains(object.id) },
                        set: { enabled in
                            if enabled { profiles[selection].objects.insert(object.id) }
                            else { profiles[selection].objects.remove(object.id) }
                        }))
                }
                if selection < 3 {
                    Button("Restaurar perfil") { profiles[selection] = AlertProfile.defaults[selection] }
                } else {
                    Button("Eliminar perfil", role: .destructive) {
                        let old = selection
                        selection = 0
                        profiles.remove(at: old)
                    }
                }
                TextField("Nuevo perfil", text: $customName)
                Button("Crear perfil") {
                    var profile = AlertProfile([])
                    profile.name = customName
                    profiles.append(profile)
                    selection = profiles.count - 1
                    customName = ""
                }.disabled(customName.isEmpty)
                NavigationLink("Objetos personales") {
                    PersonalObjects(objects: $objects) { id in
                        objects.removeAll { $0.id == id }
                        for index in profiles.indices { profiles[index].objects.remove(id) }
                    }
                }
            }.disabled(frames != nil || starting)
        }
        .navigationTitle("Modo proactivo")
        .task {
            guard !loaded else { return }
            if FileManager.default.fileExists(atPath: file.path) {
                guard let bytes = try? Data(contentsOf: file),
                      let saved = try? JSONDecoder().decode(Preferences.self, from: bytes),
                      saved.profiles.count >= 3 else { failed = true; return }
                profiles = saved.profiles
                objects = saved.objects
            }
            loaded = true
        }
        .onChange(of: objects.map(\.id)) { _, _ in persist() }
        .onDisappear { stop(); persist() }
        .onChange(of: phase) { _, state in if state == .background { stop(); persist() } }
        .onChange(of: consent) { _, allowed in if !allowed { stop() } }
    }

    private func persist() {
        guard loaded else { return }
        do {
            try FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
            try JSONEncoder().encode(Preferences(profiles: profiles, objects: objects)).write(to: file, options: [.atomic, .completeFileProtection])
            var url = file
            var options = URLResourceValues()
            options.isExcludedFromBackup = true
            try url.setResourceValues(options)
        } catch { failed = true }
    }

    @MainActor private func start() async {
        let token = generation
        starting = true
        failed = false
        result = ""
        defer { starting = false }
        guard await AVCaptureDevice.requestAccess(for: .video),
              let key = try? Credential.read(), !key.isEmpty else { failed = true; return }
        guard token == generation, consent else { return }
        let source = FrameSource(interval: 3) { bytes in
            Task { @MainActor in
                guard token == generation, pending == nil, consent else { return }
                pending = Task {
                    defer { if token == generation { pending = nil } }
                    do {
                        let turn = try await Gemini.send(key: key, model: model, detail: .minimum,
                            language: spanish ? "es" : "en", history: [],
                            question: profiles[selection].prompt(spanish: spanish, known: objects),
                            media: [Media(bytes, mimeType: "image/jpeg")])
                        guard token == generation else { return }
                        let text = turn.answer.replacingOccurrences(of: "```json", with: "")
                            .replacingOccurrences(of: "```", with: "")
                        let detection = try JSONDecoder().decode(Detection.self, from: Data(text.utf8))
                        guard detection.detected, let alert = detection.announcement, !alert.isEmpty,
                              result != alert || Date().timeIntervalSince(last) > 12 else { return }
                        result = alert
                        last = Date()
                        if UIAccessibility.isVoiceOverRunning {
                            UIAccessibility.post(notification: .announcement, argument: alert)
                        } else {
                            speaker.stopSpeaking(at: .immediate)
                            speaker.speak(AVSpeechUtterance(string: alert))
                        }
                    } catch {
                        if token == generation { stop(); failed = true }
                    }
                }
            }
        }
        do { try source.start(); frames = source }
        catch { failed = true }
    }

    private func stop() {
        generation = UUID()
        frames?.stop()
        frames = nil
        pending?.cancel()
        pending = nil
        speaker.stopSpeaking(at: .immediate)
    }
}
