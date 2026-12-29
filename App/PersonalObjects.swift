import PhotosUI
import SwiftUI
import RayoCore

struct PersonalObjects: View {
    @AppStorage("model") private var model = Gemini.models[0]
    @AppStorage("consent") private var consent = false
    @Binding var objects: [PersonalObject]
    let remove: (UUID) -> Void
    @State private var name = ""
    @State private var features = ""
    @State private var pictures: [PhotosPickerItem] = []
    @State private var pending: Task<Void, Never>?
    @State private var failed = false

    var body: some View {
        Form {
            Section(header: SectionTitle("Añadir objeto")) {
                TextField("Nombre", text: $name)
                PhotosPicker(selection: $pictures, maxSelectionCount: 4, matching: .images) {
                    Text("Fotos de referencia: \(pictures.count)").frame(minHeight: 44)
                }
                Button("Generar perfil visual con Gemini") {
                    pending = Task { await generate() }
                }.disabled(!consent || name.isEmpty || pictures.isEmpty)
                TextField("Rasgos distintivos", text: $features, axis: .vertical)
                Button("Guardar") {
                    objects.append(PersonalObject(name: name, features: features))
                    name = ""
                    features = ""
                    pictures = []
                }.disabled(name.isEmpty || features.isEmpty)
            }.disabled(pending != nil)
            if pending != nil {
                ProgressView("Procesando…")
                Button("Cancelar") { pending?.cancel() }
            }
            if failed { Text("Revisa los permisos, la clave de Gemini y la conexión.") }
            ForEach(objects) { object in
                Section {
                    Text(object.name).font(.headline)
                    Text(object.features)
                    Button("Eliminar", role: .destructive) { remove(object.id) }
                }
            }
        }
        .navigationTitle("Objetos personales")
        .onDisappear { pending?.cancel() }
    }

    @MainActor private func generate() async {
        defer { pending = nil }
        failed = false
        do {
            let key = try Credential.read()
            var media: [Media] = []
            for picture in pictures {
                guard let raw = try await picture.loadTransferable(type: Data.self),
                      let image = UIImage(data: raw), let data = image.jpegData(compressionQuality: 0.8) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                media.append(Media(data, mimeType: "image/jpeg"))
            }
            guard consent else { return }
            try Task.checkCancellation()
            let prompt = """
            Return only a distinctive visual profile of the object named \(name) in two or three sentences.
            Focus on color, contrast, shape, material, wear, texture, logos and accessories that distinguish
            the object from similar ones in a live camera feed. Do not describe the surrounding area.
            """
            let turn = try await Gemini.send(key: key, model: model, detail: .medium,
                language: Locale.preferredLanguages.first ?? "es", history: [], question: prompt, media: media)
            try Task.checkCancellation()
            features = turn.answer
            UIAccessibility.post(notification: .announcement, argument: features)
        } catch { failed = !Task.isCancelled }
    }
}
