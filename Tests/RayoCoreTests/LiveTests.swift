import Foundation
import Testing
@testable import RayoCore

@Test func liveModes() throws {
    var config = LiveConfig()
    let initial = String(decoding: try config.setup(), as: UTF8.self)
    #expect(initial.contains("START_SENSITIVITY_HIGH"))
    #expect(!initial.contains("thinkingConfig"))
    config.manual = true
    config.thinking = "LOW"
    let manual = String(decoding: try config.setup(handle: "abc"), as: UTF8.self)
    #expect(manual.contains("thinkingLevel"))
    #expect(manual.contains("abc"))
    #expect(!manual.contains("START_SENSITIVITY_HIGH"))
}
@Test func liveAudio() throws {
    let payload = Data(#"{"serverContent":{"modelTurn":{"parts":[{"inlineData":{"data":"AQI="}}]},"outputTranscription":{"text":"Hola"}}}"#.utf8)
    #expect(try LiveEvent.decode(payload) == [.audio(Data([1,2])), .transcript("Hola")])
}
@Test func interruptAndResume() throws {
    let payload = Data(#"{"serverContent":{"interrupted":true},"sessionResumptionUpdate":{"resumable":true,"newHandle":"abc"},"goAway":{}}"#.utf8)
    #expect(try LiveEvent.decode(payload) == [.interrupted, .resume("abc"), .reconnect])
}
