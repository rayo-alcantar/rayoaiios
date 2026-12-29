import Foundation
import UniformTypeIdentifiers
import RayoCore

enum FileImport {
    static let videoLimit = 550 * 1024 * 1024
    static let otherLimit = 100_000_000

    static func read(_ url: URL) async throws -> Media {
        try await Task.detached(priority: .userInitiated) {
            guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
            defer { url.stopAccessingSecurityScopedResource() }
            let info = try url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey, .isRegularFileKey])
            guard info.isRegularFile == true, let type = info.contentType,
                  let mime = type.preferredMIMEType, let size = info.fileSize, size > 0,
                  size <= (type.conforms(to: .movie) ? videoLimit : otherLimit) else {
                throw Gemini.Failure.tooLarge
            }
            // Keep a private snapshot while the source is security scoped. Unlink it after mapping.
            let copy = URL.temporaryDirectory.appending(path: UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: copy) }
            guard FileManager.default.createFile(atPath: copy.path, contents: nil,
                                                 attributes: [.protectionKey: FileProtectionType.complete]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            let source = try FileHandle(forReadingFrom: url)
            defer { try? source.close() }
            let destination = try FileHandle(forWritingTo: copy)
            var copied = 0
            do {
                while let chunk = try source.read(upToCount: 1_048_576), !chunk.isEmpty {
                    copied += chunk.count
                    guard copied <= size else { throw Gemini.Failure.tooLarge }
                    try destination.write(contentsOf: chunk)
                }
                try destination.close()
            } catch {
                try? destination.close()
                throw error
            }
            guard copied == size else { throw CocoaError(.fileReadCorruptFile) }
            return Media(try Data(contentsOf: copy, options: .alwaysMapped), mimeType: mime)
        }.value
    }
}
