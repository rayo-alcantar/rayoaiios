import Foundation
import Testing
@testable import RayoCore

@Test func multimodalFollowUp() throws {
    var chat = Conversation()
    chat.append(Turn(question: "Describe", answer: "Una flor", media: [Media(Data([1,2]), mimeType: "image/jpeg")]))
    let restored = try JSONDecoder().decode(Conversation.self, from: JSONEncoder().encode(chat))
    let request = try Gemini.request(key: "test-key", model: "../invalid", detail: .minimum, language: "es",
                                     history: restored.turns, question: "¿Color?", media: [])
    #expect(request.url?.absoluteString.contains(Gemini.models[0]) == true)
    #expect(request.url?.absoluteString.contains("test-key") == false)
    let json = try #require(JSONSerialization.jsonObject(with: request.httpBody!) as? [String: Any])
    let contents = try #require(json["contents"] as? [[String: Any]])
    #expect(contents.compactMap { $0["role"] as? String } == ["user", "model", "user"])
    let parts = try #require(contents.first?["parts"] as? [[String: Any]])
    #expect((parts.first?["inlineData"] as? [String:String])?["data"] == "AQI=")
}

@Test func excludeThoughts() throws {
    let data = Data(#"{"candidates":[{"content":{"parts":[{"thought":true,"text":"ignored"},{"text":"Roja"}]}}]}"#.utf8)
    #expect(try Gemini.answer(data, status: 200) == "Roja")
}
@Test func errors() {
    #expect(throws: Gemini.Failure.rejected(429)) { try Gemini.answer(Data(), status: 429) }
    #expect(throws: Gemini.Failure.empty) { try Gemini.answer(Data("{}".utf8), status: 200) }
}
