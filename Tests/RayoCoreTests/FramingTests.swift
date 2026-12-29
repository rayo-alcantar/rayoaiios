import Testing
import RayoCore

@Test func guidedCapture() {
    var framing = Framing()
    #expect(framing.evaluate(centers: [0.1]) == .left)
    #expect(framing.evaluate(centers: [0.5]) == .center)
    #expect(framing.evaluate(centers: [0.5, 0.4]) == .multiple(2))
    #expect(framing.stable == 0)
    for _ in 0..<3 { _ = framing.evaluate(centers: [0.5]) }
    #expect(framing.stable == 3)
    #expect(framing.evaluate(centers: []) == .absent)
    #expect(framing.stable == 0)
}
