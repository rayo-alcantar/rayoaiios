import Testing
import Foundation
@testable import RayoCore

@Test func archiveLifecycle() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let archive = Archive(root: root)
    var chat = Conversation()
    let bytes = Data(repeating: 123, count: 1_000_000)
    chat.append(Turn(question: "PDF", answer: "Texto", media: [Media(bytes, mimeType: "application/pdf")]))
    try await archive.save(chat)
    let entries = try await archive.list()
    var item = try #require(entries.first)
    item.title = "Documento"
    try await archive.rename(item)
    let file = root.appendingPathComponent(item.id.uuidString).appendingPathComponent("chat.json")
    #expect(try Data(contentsOf: file).count < 1024)
    let restored = try await archive.load(item.id)
    #expect(restored.title == "Documento")
    #expect(restored.turns.first?.media.first?.data == bytes)
    try await archive.delete(item)
    #expect(try await archive.list().isEmpty)
    #expect(!FileManager.default.fileExists(atPath: file.path))
}

@Test func visibilityAndSearch() {
    var chat = Conversation()
    chat.append(Turn(question: "Imagen", answer: "Una mesa azul", media: []))
    var item = ConversationSummary(chat)
    #expect(item.matches(" MESA ", favorites: false, showHidden: false))
    #expect(!item.matches("", favorites: true, showHidden: false))
    item.favorite = true
    item.hidden = true
    #expect(!item.matches("", favorites: true, showHidden: false))
    #expect(item.matches("azul", favorites: true, showHidden: true))
}
