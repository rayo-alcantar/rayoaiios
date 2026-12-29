import Testing
import Foundation
@testable import RayoCore

@Test func profiles() throws {
    #expect(Target.allCases.count == 8)
    let profiles = AlertProfile.defaults
    #expect(profiles[0].targets.contains(.traffic_lights))
    #expect(!profiles[1].targets.contains(.traffic_lights))
    #expect(profiles[2].targets.contains(.seats))
    #expect(profiles[0].prompt(spanish: true).contains("Semáforos"))
    #expect(profiles[0].prompt(spanish: false).contains("traffic signals"))
    let negative = try JSONDecoder().decode(Detection.self, from: Data(#"{"detected":false,"announcement":null}"#.utf8))
    #expect(!negative.detected && negative.announcement == nil)
}

@Test func personalTargetPrivacy() throws {
    let wallet = PersonalObject(name: "wallet", features: "bright blue")
    let keys = PersonalObject(name: "keys", features: "green ring")
    var profile = AlertProfile([])
    profile.objects.insert(keys.id)
    let restored = try JSONDecoder().decode(AlertProfile.self, from: JSONEncoder().encode(profile))
    let prompt = restored.prompt(spanish: false, known: [wallet, keys])
    #expect(prompt.contains("green ring"))
    #expect(!prompt.contains("bright blue"))
}
