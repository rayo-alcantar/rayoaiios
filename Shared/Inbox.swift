import Foundation
import UniformTypeIdentifiers

struct Inbox {
    static let group = "group.com.rayoai.ios"
    static func folder() throws -> URL {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else {
            throw CocoaError(.fileWriteNoPermission)
        }
        var inbox = root.appending(path: "Inbox")
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try inbox.setResourceValues(values)
        return inbox
    }

    static func next() throws -> URL? {
        try FileManager.default.contentsOfDirectory(at: folder(), includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "ready" }.sorted { $0.lastPathComponent < $1.lastPathComponent }.first
    }
}
