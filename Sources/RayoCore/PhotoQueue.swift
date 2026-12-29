import Foundation

/// The identity is persisted before uploading so a restart can find already saved conversations.
public struct PhotoQueue: Sendable {
    public struct Entry: Codable, Sendable {
        public let filename: String
        public let conversationID: UUID
    }
    public let entries: [Entry]

    public static func open(in directory: URL, photos: [URL]) throws -> PhotoQueue {
        let file = directory.appendingPathComponent("queue.json")
        let entries: [Entry]
        let restoring = FileManager.default.fileExists(atPath: file.path)
        if restoring {
            entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))
        } else {
            entries = photos.map { Entry(filename: $0.lastPathComponent, conversationID: UUID()) }
        }
        guard (3...50).contains(entries.count),
              Set(entries.map(\.conversationID)).count == entries.count,
              Set(entries.map(\.filename)).count == entries.count,
              entries.allSatisfy({ $0.filename.range(of: #"^[0-9]{3}\.[a-zA-Z0-9]+$"#, options: .regularExpression) != nil }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if !restoring {
            let data = try JSONEncoder().encode(entries)
            #if os(iOS)
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: file, options: .atomic)
            #endif
        }
        return PhotoQueue(entries: entries)
    }

    public func conversation(at index: Int) -> Conversation {
        var chat = Conversation()
        chat.id = entries[index].conversationID
        return chat
    }
}
