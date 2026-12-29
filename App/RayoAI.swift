import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
import RayoCore

@main
struct RayoAI: App {
    static let accent = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 208/255, green: 188/255, blue: 1, alpha: 1)
            : UIColor(red: 102/255, green: 80/255, blue: 164/255, alpha: 1)
    }

    // Android uses #00B8FF. Darken it on light surfaces for small tab labels.
    static let navigationAccent = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0, green: 184/255, blue: 1, alpha: 1)
            : UIColor(red: 0, green: 91/255, blue: 128/255, alpha: 1)
    }

    init() {
        #if DEBUG
        // Reset once so completing onboarding can persist during the test.
        if ProcessInfo.processInfo.arguments.contains("-resetWelcomeForUITests") {
            UserDefaults.standard.removeObject(forKey: "welcomeCompleted")
        }
        #endif
        UITabBar.appearance().unselectedItemTintColor = UIColor { traits in
            UIColor(white: traits.userInterfaceStyle == .dark ? 0.82 : 0.28, alpha: 1)
        }
    }

    var body: some Scene {
        WindowGroup { Workspace().tint(Color(uiColor: Self.accent)) }
    }
}

private struct SendButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color(uiColor: RayoAI.accent) : Color(uiColor: .label))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct Workspace: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("autoShare") private var autoShare = false
    @AppStorage("quickCapture") private var quickCapture = false
    @State private var incoming: URL?
    @State private var batch: PhotoBatch?
    @AppStorage("theme") private var theme = "system"
    @AppStorage("largerText") private var largerText = false
    @Environment(\.dynamicTypeSize) private var systemSize
    @AppStorage("maxImages") private var maxImages = 3
    @AppStorage("videoDetail") private var videoDetail = DescriptionDetail.extensive
    @AppStorage("model") private var model = Gemini.models[0]
    @AppStorage("detail") private var detail = DescriptionDetail.extensive
    @AppStorage("speak") private var speak = false
    @AppStorage("sound") private var sound = true
    @AppStorage("consent") private var consent = false
    @State private var chat = Conversation()
    @State private var history: [ConversationSummary] = []
    @State private var archive = Archive(root: URL.applicationSupportDirectory.appending(path: "Conversations"))
    @State private var draft = ""
    @State private var media: [Media] = []
    @State private var pictures: [PhotosPickerItem] = []
    @State private var camera = false
    @State private var guided = false
    @State private var dictating = false
    @State private var files = false
    @State private var busy = false
    @State private var message: String?
    @AppStorage("welcomeCompleted") private var welcomeCompleted = false
    @State private var loaded = false
    @State private var cameraDenied = false
    @State private var savedCredential = ""
    @State private var key = ""
    @State private var tab = 0
    @State private var filter = ""
    @State private var speaker = AVSpeechSynthesizer()
    @State private var player: AVAudioPlayer?
    @State private var rename: ConversationSummary?
    @State private var newTitle = ""
    @State private var favorites = false
    @AppStorage("showHidden") private var showHidden = false
    @State private var selection: Set<UUID> = []
    @State private var deletion: [ConversationSummary] = []
    @State private var selecting = false
    @State private var sending: Task<Void, Never>?

    var body: some View {
        Group {
            if !loaded {
                ProgressView()
            } else if !welcomeCompleted {
                NavigationStack {
                    Welcome { configure in
                        tab = configure ? 2 : 0
                        welcomeCompleted = true
                        checkInbox()
                    }
                }
            } else {
                mainTabs
            }
        }
        .preferredColorScheme(theme == "dark" ? .dark : theme == "light" ? .light : nil)
        .dynamicTypeSize(largerText ? max(systemSize, .xxLarge) : systemSize)
        .task {
            guard !loaded else { return }
            defer { loaded = true }
            do {
                key = try Credential.read()
                savedCredential = key
                if !key.isEmpty { welcomeCompleted = true }
                history = try await archive.list()
                checkInbox()
            } catch { message = String(localized: "No se pudieron leer los datos protegidos.") }
        }
        .onChange(of: consent) { _, allowed in
            if !allowed { sending?.cancel(); autoShare = false; quickCapture = false }
        }
        .privacySensitive()
        .overlay {
            if phase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() }
        }
        .onChange(of: phase) { _, value in
            if value == .background { speaker.stopSpeaking(at: .immediate) }
            if value == .active && loaded && !busy {
                checkInbox()
                Task {
                    if let entries = try? await archive.list() { history = entries }
                }
            }
        }
        .alert("RayoAI", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("Aceptar") {}
        } message: { Text(message ?? "") }
    }

    private var mainTabs: some View {
        TabView(selection: $tab) {
            home.tint(Color(uiColor: RayoAI.accent))
                .tabItem { Label("Inicio", systemImage: "house.fill") }.tag(0)
            library.tint(Color(uiColor: RayoAI.accent))
                .tabItem { Label("Historial", systemImage: "clock.arrow.circlepath") }.tag(1)
            Tools { file in attach(file); tab = 0 }
                .disabled(busy).tint(Color(uiColor: RayoAI.accent))
                .tabItem { Label("Herramientas", systemImage: "wrench.fill") }.tag(3)
            NavigationStack { About().readableTabContent() }
                .tint(Color(uiColor: RayoAI.accent))
                .tabItem { Label("Acerca de", systemImage: "info.circle.fill") }.tag(4)
            settings.tint(Color(uiColor: RayoAI.accent))
                .tabItem { Label("Ajustes", systemImage: "gearshape.fill") }.tag(2)
        }
        .tint(Color(uiColor: RayoAI.navigationAccent))
        .sheet(item: $batch, onDismiss: {
            incoming = try? Inbox.next()
            Task {
                do { history = try await archive.list() }
                catch { message = String(localized: "No se pudieron leer los datos protegidos.") }
            }
        }) { batch in
            BatchView(batch: batch, archive: archive, opened: open)
        }
    }

    private var home: some View {
        NavigationStack {
            List {
                if let incoming, !busy {
                    Section(header: SectionTitle("Contenido compartido")) {
                        Button("Importar") { importShare(incoming) }
                            .disabled(busy || !draft.isEmpty || !media.isEmpty)
                        Button("Descartar", role: .destructive) {
                            do { try FileManager.default.removeItem(at: incoming); checkInbox() }
                            catch { message = String(localized: "No se pudo actualizar el historial.") }
                        }
                    }
                }
                if !consent || key.isEmpty || key != savedCredential {
                    Section(header: SectionTitle("Primeros pasos")) {
                        Text("Guarda la clave y autoriza el envío a Gemini.")
                        Button("Configurar Gemini") { tab = 2 }.frame(minHeight: 44)
                    }
                }
                if chat.turns.isEmpty {
                    Section {
                        Image("logo_rayoai").frame(maxWidth: .infinity).accessibilityHidden(true)
                        Text("Adjunta contenido o escribe una pregunta para comenzar.")
                    }
                }
                ForEach(chat.turns) { turn in
                    Section {
                        Text(turn.question).font(.headline)
                        ForEach(turn.media.indices, id: \.self) { index in
                            MediaRow(file: turn.media[index], position: index + 1)
                        }
                        Text(turn.answer).textSelection(.enabled)
                        ViewThatFits {
                            HStack { actions(turn.answer) }
                            VStack { actions(turn.answer) }
                        }.buttonStyle(.borderless)
                    }
                }
                Section(header: SectionTitle("Mensaje")) {
                    attachments
                    if media.contains(where: { $0.mimeType.hasPrefix("audio/") }) {
                        Button("Transcribir audio") {
                            draft = String(localized: "Transcribe literalmente el audio en su idioma original, sin resumir ni corregir. Conserva repeticiones y muletillas. Indica [inaudible] donde no se entienda. Devuelve solo la transcripción.")
                        }.disabled(busy).frame(minHeight: 44)
                    }
                    if media.contains(where: { $0.mimeType.hasPrefix("image/") || $0.mimeType == "application/pdf" }) {
                        Button("Extraer texto") {
                            draft = String(localized: "Transcribe solo el texto visible en orden de lectura. Conserva títulos, párrafos, listas y tablas. Marca lo ilegible sin inventar información.")
                        }.disabled(busy).frame(minHeight: 44)
                    }
                    Button {
                        guard consent, !key.isEmpty, key == savedCredential else {
                            tab = 2
                            message = String(localized: "Guarda la clave y autoriza el envío a Gemini.")
                            return
                        }
                        speaker.stopSpeaking(at: .immediate)
                        dictating = true
                    } label: {
                        Label("Dictar mensaje", systemImage: "mic").frame(minHeight: 44)
                    }.disabled(busy)
                    TextField("Pregunta o instrucciones", text: $draft, axis: .vertical)
                        .disabled(busy)
                        .frame(minHeight: 44)
                    if busy {
                        ProgressView("Procesando…")
                        if sending != nil {
                            Button("Cancelar") { sending?.cancel() }.frame(minHeight: 44)
                        }
                    } else {
                        Button {
                            busy = true
                            sending = Task { await send() }
                        } label: {
                            Label("Enviar a Gemini", systemImage: "paperplane.fill").frame(minHeight: 44)
                        }
                        .buttonStyle(SendButtonStyle())
                        .disabled(media.isEmpty && draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .readableTabContent().navigationTitle("RayoAI")
            .toolbar {
                Button("Nueva conversación", systemImage: "square.and.pencil") { open(Conversation()) }
                    .disabled(busy)
            }
            .sheet(isPresented: $dictating) {
                DictationView(draft: draft) { text, submit in
                    draft = text
                    if submit {
                        busy = true
                        sending = Task { await send() }
                    }
                }
            }
            .alert("Revisa el permiso de cámara.", isPresented: $cameraDenied) {
                Button("Abrir ajustes de iOS") { openSystemSettings() }
                Button("Cancelar", role: .cancel) {}
            }
            .fullScreenCover(isPresented: $guided) { GuidedCamera { addImage($0) } }
            .fullScreenCover(isPresented: $camera) {
                Camera { image in
                    camera = false
                    if let image { addImage(image) }
                }
            }
            .fileImporter(isPresented: $files, allowedContentTypes: [.pdf, .audio, .movie, .image, .plainText]) {
                guard case .success(let url) = $0 else { return }
                busy = true
                Task {
                    defer { busy = false }
                    do { attach(try await FileImport.read(url)) }
                    catch { message = String(localized: "Revisa el archivo. El límite es de 550 MiB para video local y 100 MB para otros adjuntos.") }
                }
            }
        }
    }

    private func openCamera(guidedMode: Bool) {
        Task {
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                cameraDenied = true
                return
            }
            guard tab == 0, phase != .background else { return }
            if guidedMode { guided = true } else { camera = true }
        }
    }

    @ViewBuilder private var attachments: some View {
        Group {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { openCamera(guidedMode: true) } label: {
                    Label("Cámara guiada", systemImage: "viewfinder").frame(minHeight: 44)
                }
                Button {
                    openCamera(guidedMode: false)
                } label: { Label("Cámara", systemImage: "camera").frame(minHeight: 44) }
            }
            PhotosPicker(selection: $pictures, maxSelectionCount: maxImages, selectionBehavior: .ordered, matching: .images) {
                Label("Galería", systemImage: "photo.on.rectangle").frame(minHeight: 44)
            }
            .onChange(of: pictures) { _, items in
                guard !items.isEmpty else { return }
                busy = true
                Task {
                    defer { busy = false; pictures = [] }
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                            addImage(image)
                        } else { message = String(localized: "No se pudo leer la imagen.") }
                    }
                }
            }
            Button {
                files = true
            } label: { Label("Archivo", systemImage: "paperclip").frame(minHeight: 44) }
            ForEach(media.indices, id: \.self) { index in
                Button(role: .destructive) {
                    media.remove(at: index)
                } label: {
                    Text("Quitar adjunto \(index + 1) · \(media[index].mimeType)").frame(minHeight: 44)
                }
            }
        }.disabled(busy)
    }

    @ViewBuilder private func actions(_ text: String) -> some View {
        Button("Leer") { read(text) }.frame(minHeight: 44)
        Button("Detener") { speaker.stopSpeaking(at: .immediate) }.frame(minHeight: 44)
        Button("Copiar") {
            UIPasteboard.general.setItems([[UTType.plainText.identifier: text]],
                                          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
            announce(String(localized: "Copiado"))
        }.frame(minHeight: 44)
        ShareLink(item: text) { Text("Compartir").frame(minHeight: 44) }
    }

    private var library: some View {
        NavigationStack {
            List {
                Toggle("Favoritos", isOn: $favorites)
                Toggle("Mostrar conversaciones ocultas", isOn: $showHidden)
                ForEach(history.filter { $0.matches(filter, favorites: favorites, showHidden: showHidden) }) { item in
                    historyRow(item)
                }
            }
            .toolbar {
                Button(selecting ? "Cancelar" : "Seleccionar") {
                    selection.removeAll()
                    selecting.toggle()
                }
                if selecting {
                    Button("Eliminar", role: .destructive) {
                        deletion = history.filter { selection.contains($0.id) }
                    }.disabled(selection.isEmpty)
                } else {
                    Button("Eliminar todo el historial", systemImage: "trash", role: .destructive) {
                        deletion = history
                    }.disabled(history.isEmpty)
                }
            }
            .disabled(busy)
            .searchable(text: $filter)
            .readableTabContent().navigationTitle("Historial")
            .alert("Renombrar", isPresented: Binding(get: { rename != nil }, set: { if !$0 { rename = nil } })) {
                TextField("Título", text: $newTitle)
                Button("Guardar") {
                    guard var item = rename, !newTitle.isEmpty else { return }
                    item.title = newTitle
                    update(item)
                }
                Button("Cancelar", role: .cancel) {}
            }
            .confirmationDialog("Eliminar conversaciones", isPresented: Binding(
                get: { !deletion.isEmpty }, set: { if !$0 { deletion = [] } }),
                titleVisibility: .visible, presenting: deletion) { items in
                Button("Eliminar", role: .destructive) { remove(items) }
            } message: { items in
                Text("Se eliminarán \(items.count) conversaciones. Esta acción no se puede deshacer.")
            }
        }
    }

    private func historyRow(_ item: ConversationSummary) -> some View {
        Button {
            if selecting {
                if !selection.insert(item.id).inserted { selection.remove(item.id) }
                return
            }
            busy = true
            Task {
                defer { busy = false }
                do { open(try await archive.load(item.id)) }
                catch { message = String(localized: "No se pudieron leer los datos protegidos.") }
            }
        } label: {
            VStack(alignment: .leading) {
                if selection.contains(item.id) { Label("Seleccionado", systemImage: "checkmark") }
                if item.favorite { Label("Favorito", systemImage: "star.fill") }
                if item.hidden { Label("Oculto", systemImage: "eye.slash") }
                Text(item.title).font(.headline)
                Text(item.description).lineLimit(2)
                Text(item.updated, style: .date).font(.caption)
            }.frame(minHeight: 44)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button(item.favorite ? "Quitar de favoritos" : "Marcar como favorito") {
                var changed = item
                changed.favorite.toggle()
                update(changed)
            }
            Button(item.hidden ? "Mostrar" : "Ocultar") {
                var changed = item
                changed.hidden.toggle()
                update(changed)
            }
        }
        .swipeActions(allowsFullSwipe: false) {
            Button("Eliminar", role: .destructive) { deletion = [item] }
            Button("Renombrar") { newTitle = item.title; rename = item }
        }
    }

    private func remove(_ items: [ConversationSummary]) {
        busy = true
        Task {
            defer { busy = false; selecting = false; selection.removeAll() }
            do {
                for item in items {
                    try await archive.delete(item)
                    history.removeAll { $0.id == item.id }
                    if chat.id == item.id { chat = Conversation(); draft = ""; media = [] }
                }
            } catch { message = String(localized: "No se pudo actualizar el historial.") }
        }
    }

    private var settings: some View {
        NavigationStack {
            Form {
                NavigationLink("Bienvenido a RayoAI") {
                    Welcome()
                }
                Section(header: SectionTitle("Google Gemini")) {
                    Text("Al enviar, Google recibe tu mensaje, los adjuntos y los turnos anteriores de esta conversación. El historial se guarda en este dispositivo.")
                    Link("Privacidad de Google", destination: URL(string: "https://policies.google.com/privacy")!)
                    Toggle("Permitir el envío a Gemini", isOn: $consent).foregroundStyle(Color(uiColor: .label))
                    Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
                        Label("Obtener clave en Google AI Studio", systemImage: "arrow.up.right.square")
                            .foregroundStyle(Color(uiColor: .label)).frame(minHeight: 44)
                    }
                    SecureField("Clave de API", text: $key, prompt: Text("Clave de API").foregroundColor(Color(uiColor: .label)))
                        .textInputAutocapitalization(.never).autocorrectionDisabled().frame(minHeight: 44)
                    Button("Guardar clave") {
                        do {
                            key = key.trimmingCharacters(in: .whitespacesAndNewlines)
                            try Credential.save(key)
                            savedCredential = key
                            if !key.isEmpty && consent { tab = 0 }
                            announce(String(localized: "Ajustes guardados"))
                        } catch { message = String(localized: "No se pudo guardar la clave.") }
                    }.frame(minHeight: 44)
                    Picker("Modelo", selection: $model) {
                        ForEach(Gemini.models, id: \.self) { Text($0) }
                    }
                }
                NavigationLink("Preferencias") { preferences }
            }.readableTabContent().navigationTitle("Ajustes")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var preferences: some View {
        Form {
                Section(header: SectionTitle("Captura rápida")) {
                    Toggle("Permitir capturas desde Atajos", isOn: $quickCapture)
                    Text("En Atajos combina Tomar captura de pantalla, Describir captura con RayoAI y Leer texto. La captura se envía a Gemini y se guarda en Historial. Puedes asignar el atajo a Tocar atrás.")
                }
                Section(header: SectionTitle("Apariencia")) {
                    Picker("Tema", selection: $theme) {
                        Text("Sistema").tag("system")
                        Text("Claro").tag("light")
                        Text("Oscuro").tag("dark")
                    }
                    Toggle("Ampliar texto", isOn: $largerText)
                }
                Section(header: SectionTitle("Descripción")) {
                    Stepper("Máximo de imágenes: \(maxImages)", value: $maxImages, in: 1...20)
                    Picker("Detalle de video", selection: $videoDetail) {
                        Text("Extenso").tag(DescriptionDetail.extensive)
                        Text("Medio").tag(DescriptionDetail.medium)
                        Text("Mínimo").tag(DescriptionDetail.minimum)
                    }
                    Picker("Nivel de detalle", selection: $detail) {
                        Text("Extenso").tag(DescriptionDetail.extensive)
                        Text("Medio").tag(DescriptionDetail.medium)
                        Text("Mínimo").tag(DescriptionDetail.minimum)
                    }
                    Toggle("Describir al abrir contenido compartido", isOn: $autoShare)
                    Toggle("Lectura automática", isOn: $speak)
                    Toggle("Sonido al enviar", isOn: $sound)
                }
        }.navigationTitle("Preferencias")
    }

    private func update(_ item: ConversationSummary) {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await archive.rename(item)
                if chat.id == item.id {
                    chat.title = item.title
                    chat.favorite = item.favorite
                    chat.hidden = item.hidden
                }
                history = try await archive.list()
            } catch { message = String(localized: "No se pudo actualizar el historial.") }
        }
    }

    private func open(_ item: Conversation) {
        speaker.stopSpeaking(at: .immediate)
        chat = item
        draft = ""
        media = []
        tab = 0
    }

    private func checkInbox() {
        guard welcomeCompleted, batch == nil, !dictating else { return }
        incoming = try? Inbox.next()
        if let incoming, !busy, draft.isEmpty, media.isEmpty, consent, !key.isEmpty, key == savedCredential {
            tab = 0
            if autoShare { importShare(incoming) }
        }
    }

    private func importShare(_ url: URL) {
        do {
            var items: [Media] = []
            var text: [String] = []
            let files = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
                .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
            if files.contains(where: { $0.lastPathComponent == "queue.json" }) ||
                (files.count >= 3 && files.allSatisfy({ UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true })) {
                batch = PhotoBatch(queue: try PhotoQueue.open(in: url, photos: files), folder: url)
                return
            }
            for file in files {
                if file.pathExtension == "txt" {
                    text.append(try String(contentsOf: file, encoding: .utf8))
                } else if let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType {
                    items.append(Media(try Data(contentsOf: file), mimeType: mime))
                } else { throw CocoaError(.fileReadUnsupportedScheme) }
            }
            try FileManager.default.removeItem(at: url)
            open(Conversation())
            media = items
            draft = text.joined(separator: "\n")
            if items.count == 2 && items.allSatisfy({ $0.mimeType.hasPrefix("image/") }) && draft.isEmpty {
                draft = String(localized: "Describe la primera foto.")
            }
            incoming = try? Inbox.next()
            if autoShare, consent, !key.isEmpty, key == savedCredential {
                busy = true
                sending = Task { await send() }
            }
        } catch { message = String(localized: "No se pudieron leer los datos protegidos.") }
    }

    private func addImage(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.85) else {
            message = String(localized: "No se pudo leer la imagen.")
            return
        }
        attach(Media(data, mimeType: "image/jpeg"))
    }

    private func attach(_ file: Media) {
        if file.mimeType.hasPrefix("image/"), media.filter({ $0.mimeType.hasPrefix("image/") }).count >= maxImages {
            message = String(localized: "Máximo de imágenes: \(maxImages)")
            return
        }
        let all = media + [file]
        let total = all.reduce(0) { $0 + $1.data.count }
        let other = all.filter { !$0.mimeType.hasPrefix("video/") }.reduce(0) { $0 + $1.data.count }
        guard total <= FileImport.videoLimit, other <= FileImport.otherLimit else {
            message = String(localized: "Revisa el archivo. El límite es de 550 MiB para video local y 100 MB para otros adjuntos.")
            return
        }
        media.append(file)
        announce(String(localized: "Adjunto añadido"))
    }

    private func read(_ text: String) {
        speaker.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: Locale.preferredLanguages.first)
        speaker.speak(utterance)
    }

    private func announce(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    @MainActor private func send() async {
        busy = true
        defer { busy = false; sending = nil }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let video = media.contains { $0.mimeType.hasPrefix("video/") } || VideoLink.youtube(text) != nil
        let question: String
        if video && (text.isEmpty || VideoLink.youtube(text) == text) {
            question = String(localized: "Describe el video en orden cronológico, incluyendo sonidos, acciones y texto visible.") + " " + text
        } else {
            question = text.isEmpty ? String(localized: "Describe el contenido adjunto.") : text
        }
        do {
            let savedKey = try Credential.read()
            guard consent, !savedKey.isEmpty, savedKey == key else {
                tab = 2
                message = String(localized: "Guarda la clave y autoriza el envío a Gemini.")
                return
            }
            if sound, let url = Bundle.main.url(forResource: "send", withExtension: "wav") {
                player = try? AVAudioPlayer(contentsOf: url)
                player?.play()
            }
            let turn = try await Gemini.send(key: savedKey, model: model, detail: video ? videoDetail : detail,
                                             language: Locale.preferredLanguages.first ?? "es",
                                             history: chat.turns, question: question, media: media)
            try Task.checkCancellation()
            chat.append(turn)
            media = []
            draft = ""
            if speak { read(turn.answer) } else { announce(turn.answer) }
            do {
                try await archive.save(chat)
                history.removeAll { $0.id == chat.id }
                history.insert(ConversationSummary(chat), at: 0)
            } catch { message = String(localized: "No se pudo actualizar el historial.") }
        } catch Gemini.Failure.tooLarge {
            message = String(localized: "La conversación supera el límite. Inicia otra con archivos más pequeños.")
        } catch Gemini.Failure.rejected(let status) {
            message = String(localized: "Gemini rechazó la solicitud (\(status)). Revisa la clave, el modelo y la cuota.")
        } catch {
            if !Task.isCancelled { message = String(localized: "No se obtuvo respuesta. Inténtalo de nuevo.") }
        }
    }
}
