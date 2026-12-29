import Foundation
import RayoCore
import Testing

@Test func resumeLastTwoPhotos() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    let photos = ["000.jpg","001.png","002.heic"].map { directory.appendingPathComponent($0) }
    let queue = try PhotoQueue.open(in: directory, photos: photos)
    let archive = Archive(root: directory.appendingPathComponent("History"))
    var first = queue.conversation(at: 0)
    first.append(Turn(question: "Describe", answer: "Casa", media: []))
    try await archive.save(first)
    let restored = try PhotoQueue.open(in: directory, photos: Array(photos.dropFirst()))
    #expect(restored.entries.count == 3)
    #expect(restored.conversation(at: 1).id == queue.conversation(at: 1).id)
    #expect(try await archive.load(restored.entries[0].conversationID).title == "Describe")
}

@Test func rejectInvalidPhotoQueue() {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let repeated = Array(repeating: directory.appendingPathComponent("000.jpg"), count: 3)
    #expect(throws: CocoaError.self) { try PhotoQueue.open(in: directory, photos: repeated) }
}
