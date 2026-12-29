import SwiftUI
import RayoCore
import ImageIO
import UniformTypeIdentifiers

struct PhotoBatch: Identifiable {
    let id = UUID()
    let queue: PhotoQueue
    var files: [URL] { queue.entries.map { folder.appendingPathComponent($0.filename) } }
    let folder: URL

    static func image(_ file: URL) throws -> Media {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048
        ]
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let data = UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.85) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return Media(data, mimeType: "image/jpeg")
    }
}

struct BatchView: View {
    let batch: PhotoBatch
    let archive: Archive
    let opened: (Conversation) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage("model") private var model = Gemini.models[0]
    @AppStorage("detail") private var detail = DescriptionDetail.extensive
    @AppStorage("consent") private var consent = false
    @AppStorage("autoShare") private var autoShare = false
    @State private var restored = false
    @State private var completed: [Int: ConversationSummary] = [:]
    @State private var failed = Set<Int>()
    @State private var selected = 0
    @State private var running = false
    @State private var active = ""
    @State private var iteration = 0
    @State private var error = false

    var body: some View {
        NavigationStack {
            List {
                Text("Fotos: \(batch.files.count)")
                if running {
                    ProgressView(active, value: Double(completed.count + failed.count), total: Double(batch.files.count))
                } else if completed.count < batch.files.count {
                    Button("Describir fotos pendientes") { iteration += 1 }.disabled(!consent)
                    if !consent { Text("Autoriza el envío en Ajustes.") }
                }
                if error { Text("Revisa los permisos, la clave de Gemini y la conexión.") }
                if let item = completed[selected] {
                    Text("Foto \(selected + 1)").font(.headline)
                    BatchPreview(archive: archive, id: item.id)
                        .id(item.id)
                    Text(item.description).textSelection(.enabled)
                    Button("Foto anterior") { move(-1) }.disabled(!completed.keys.contains { $0 < selected })
                    Button("Foto siguiente") { move(1) }.disabled(!completed.keys.contains { $0 > selected })
                    Button("Abrir en chat") {
                        Task {
                            do {
                                let restored = try await archive.load(item.id)
                                opened(restored)
                                dismiss()
                            } catch { error = true }
                        }
                    }.disabled(running)
                }
                ForEach(failed.sorted(), id: \.self) { index in
                    Button("Reintentar foto \(index + 1)") {
                        failed.remove(index)
                        iteration += 1
                    }.disabled(running)
                }
            }
            .navigationTitle("Fotos compartidas")
            .toolbar { Button("Cerrar") { dismiss() } }
            .task(id: iteration) {
                if !restored {
                    do {
                        let history = try await archive.list()
                        let saved = Dictionary(uniqueKeysWithValues: history.map { ($0.id, $0) })
                        for (index, entry) in batch.queue.entries.enumerated() {
                            if let summary = saved[entry.conversationID] {
                                completed[index] = summary
                                selected = index
                            }
                        }
                        restored = true
                        if completed.count == batch.files.count {
                            try FileManager.default.removeItem(at: batch.folder)
                            return
                        }
                    } catch { error = true; return }
                }
                guard consent, autoShare || iteration > 0 else { return }
                await process()
            }
        }
    }

    private func move(_ offset: Int) {
        let indices = completed.keys.sorted()
        guard let current = indices.firstIndex(of: selected), indices.indices.contains(current + offset) else { return }
        selected = indices[current + offset]
    }

    @MainActor private func process() async {
        guard let key = try? Credential.read(), !key.isEmpty else { error = true; return }
        running = true
        error = false
        defer { running = false }
        if completed.count + failed.count == batch.files.count { failed.removeAll() }
        for (index, url) in batch.files.enumerated() where completed[index] == nil && !failed.contains(index) {
            guard !Task.isCancelled, consent else { return }
            do {
                announce(String(localized: "Preparando foto \(index + 1)"))
                let file = try await Task.detached { try PhotoBatch.image(url) }.value
                try Task.checkCancellation()
                announce(String(localized: "Describiendo foto \(index + 1)"))
                let turn = try await Gemini.send(key: key, model: model, detail: detail,
                    language: Locale.preferredLanguages.first ?? "es", history: [],
                    question: String(localized: "Describe el contenido adjunto."), media: [file])
                try Task.checkCancellation()
                var chat = batch.queue.conversation(at: index)
                chat.append(turn)
                chat.title = String(turn.answer.prefix(70))
                try await archive.save(chat)
                completed[index] = ConversationSummary(chat)
                selected = index
                try? FileManager.default.removeItem(at: url)
            } catch {
                if Task.isCancelled { return }
                failed.insert(index)
            }
        }
        if completed.count == batch.files.count { try? FileManager.default.removeItem(at: batch.folder) }
        announce(String(localized: "Resultado disponible"))
    }

    private func announce(_ text: String) {
        active = text
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}

private struct BatchPreview: View {
    let archive: Archive
    let id: UUID
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 260)
                    .accessibilityHidden(true)
            } else {
                Color.clear.frame(height: 1).accessibilityHidden(true)
            }
        }.task {
            guard let chat = try? await archive.load(id), !Task.isCancelled,
                  let data = chat.turns.first?.media.first?.data else { return }
            image = UIImage(data: data)
        }
    }
}
