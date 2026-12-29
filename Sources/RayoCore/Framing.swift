public struct Framing: Sendable {
    public enum Cue: Equatable, Sendable {
        case absent, left, right, center, multiple(Int)
    }
    public private(set) var stable = 0
    public init() {}

    public mutating func evaluate(centers: [Double]) -> Cue {
        if centers.count != 1 {
            stable = 0
            return centers.isEmpty ? .absent : .multiple(centers.count)
        }
        let x = centers[0]
        if (0.38...0.62).contains(x) {
            stable += 1
            return .center
        }
        stable = 0
        return x < 0.38 ? .left : .right
    }
}

public struct CaptureTimer: Sendable {
    public static let durations = [0, 3, 5, 10, 15]
    public private(set) var remaining: Int?
    public init() {}

    public mutating func start(seconds: Int, automatic: Bool) {
        remaining = !automatic && Self.durations.contains(seconds) && seconds > 0 ? seconds : nil
    }

    public mutating func tick() {
        guard let seconds = remaining, seconds > 0 else { return }
        remaining = seconds - 1
    }

    public mutating func consumeFrame() -> Bool {
        guard remaining == 0 else { return false }
        cancel()
        return true
    }

    public mutating func cancel() { remaining = nil }
}
