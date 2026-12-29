import Foundation

public struct ConversationSummary: Identifiable, Codable, Sendable {
    public let id: UUID
    public var title: String
    public let updated: Date
    public var favorite: Bool
    public var hidden: Bool
    public let description: String
    public func matches(_ query: String, favorites: Bool, showHidden: Bool) -> Bool {
        guard (!favorites || favorite), (showHidden || !hidden) else { return false }
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || title.localizedCaseInsensitiveContains(text) ||
            description.localizedCaseInsensitiveContains(text)
    }
    public init(_ chat: Conversation) {
        id = chat.id
        title = chat.title
        updated = chat.updated
        favorite = chat.favorite
        hidden = chat.hidden
        description = chat.turns.first?.answer ?? ""
    }
}

public actor Archive {
    private let root: URL
    public init(root: URL) { self.root = root }

    private func prepare() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        #if os(iOS)
        var directory = root
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        #endif
    }

    private func folder(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString) }

    private struct Entry: Codable {
        let summary: ConversationSummary
        let turns: [Turn]
    }

    private func entry(_ id: UUID) throws -> Entry {
        let file = folder(id).appendingPathComponent("chat.json")
        let entry = try JSONDecoder().decode(Entry.self, from: Data(contentsOf: file))
        guard entry.summary.id == id else { throw CocoaError(.fileReadCorruptFile) }
        return entry
    }

    public func list() throws -> [ConversationSummary] {
        try prepare()
        return try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .compactMap { url -> ConversationSummary? in
                guard let id = UUID(uuidString: url.lastPathComponent),
                      FileManager.default.fileExists(atPath: url.appendingPathComponent("chat.json").path) else { return nil }
                return try entry(id).summary
            }.sorted { $0.updated > $1.updated }
    }

    private func attachment(_ id: UUID, _ turn: Turn, _ index: Int) -> URL {
        folder(id).appendingPathComponent(turn.id.uuidString + "-\(index).bin")
    }

    public func load(_ id: UUID) throws -> Conversation {
        let stored = try entry(id)
        var chat = Conversation()
        chat.id = id
        chat.title = stored.summary.title
        chat.updated = stored.summary.updated
        chat.hidden = stored.summary.hidden
        chat.favorite = stored.summary.favorite
        chat.turns = try stored.turns.map { turn in
            var restored = turn
            restored.media = try turn.media.enumerated().map { index, file in
                let url = attachment(id, turn, index)
                return Media(try Data(contentsOf: url, options: .mappedIfSafe), mimeType: file.mimeType)
            }
            return restored
        }
        return chat
    }

    private func write(_ data: Data, to file: URL) throws {
        #if os(iOS)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: file, options: .atomic)
        #endif
    }

    public func save(_ chat: Conversation) throws {
        try prepare()
        try FileManager.default.createDirectory(at: folder(chat.id), withIntermediateDirectories: true)
        let turns = try chat.turns.map { turn in
            var record = turn
            record.media = try turn.media.enumerated().map { index, file in
                let url = attachment(chat.id, turn, index)
                if !FileManager.default.fileExists(atPath: url.path) { try write(file.data, to: url) }
                return Media(Data(), mimeType: file.mimeType)
            }
            return record
        }
        try write(JSONEncoder().encode(Entry(summary: ConversationSummary(chat), turns: turns)),
                  to: folder(chat.id).appendingPathComponent("chat.json"))
    }

    public func rename(_ item: ConversationSummary) throws {
        let previous = try entry(item.id)
        try write(JSONEncoder().encode(Entry(summary: item, turns: previous.turns)),
                  to: folder(item.id).appendingPathComponent("chat.json"))
    }

    public func delete(_ item: ConversationSummary) throws {
        try FileManager.default.removeItem(at: folder(item.id))
    }
}
