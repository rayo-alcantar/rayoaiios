import Foundation
import Testing
@testable import RayoCore

@Test func youtube() {
    #expect(VideoLink.youtube("Ver https://youtu.be/abc.") == "https://youtu.be/abc")
    #expect(VideoLink.youtube("https://youtube.com.invalid/a") == nil)
    #expect(VideoLink.youtube("https://youtube.com@invalid.example/a") == nil)
}

@Test func uploadProtection() {
    #expect(Files.trusted(URL(string: "https://generativelanguage.googleapis.com/upload/abc")!))
    #expect(!Files.trusted(URL(string: "https://generativelanguage.googleapis.com.invalid/upload")!))
    #expect(!Files.trusted(URL(string: "http://generativelanguage.googleapis.com/upload")!))
}
@Test func remoteAttachment() throws {
    let request = try Gemini.request(key: "test", model: Gemini.models[0], detail: .medium,
        language: "es", history: [], question: "¿Qué ocurre?", media: [Media(Data([1]), mimeType: "video/mp4")],
        references: [0: FileReference(fileUri: "https://example.org/video", mimeType: "video/mp4")])
    let body = String(decoding: request.httpBody!, as: UTF8.self)
    #expect(body.contains("fileData"))
    #expect(!body.contains("inlineData"))
}

@Test func partialChunkResume() throws {
    var upload = try UploadCursor(total: 10_000_000, granularity: 262_144)
    #expect(upload.next == 0..<4_194_304)
    try upload.acknowledge(2_097_152)
    #expect(upload.next == 2_097_152..<6_291_456)
    #expect(throws: Gemini.Failure.empty) { try upload.acknowledge(1) }
    #expect(throws: Gemini.Failure.empty) { try upload.acknowledge(6_291_457) }
    try upload.acknowledge(6_291_456)
    #expect(upload.next == 6_291_456..<10_000_000)
    try upload.acknowledge(10_000_000)
    #expect(upload.next.isEmpty)
}

@Test func invalidUploadSize() {
    #expect(throws: Gemini.Failure.empty) { try UploadCursor(total: 0, granularity: 1) }
    #expect(throws: Gemini.Failure.empty) { try UploadCursor(total: 1, granularity: 0) }
    #expect(throws: Gemini.Failure.empty) { try UploadCursor(total: 1, granularity: Int.max) }
}
