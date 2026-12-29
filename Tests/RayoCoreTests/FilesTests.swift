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
