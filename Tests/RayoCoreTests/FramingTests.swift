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

@Test func timerWaitsForNewFrame() {
    var timer = CaptureTimer()
    #expect(CaptureTimer.durations == [0, 3, 5, 10, 15])
    for duration in CaptureTimer.durations.dropFirst() {
        timer.start(seconds: duration, automatic: false)
        for second in (1...duration).reversed() {
            #expect(timer.remaining == second)
            #expect(timer.consumeFrame() == false)
            timer.tick()
        }
        #expect(timer.consumeFrame() == true)
        #expect(timer.consumeFrame() == false)
    }
}

@Test func timerCancellationAndAutoCapture() {
    var timer = CaptureTimer()
    timer.start(seconds: 5, automatic: true)
    #expect(timer.remaining == nil)
    timer.start(seconds: 3, automatic: false)
    timer.tick()
    timer.cancel()
    timer.tick()
    #expect(timer.consumeFrame() == false)
}
