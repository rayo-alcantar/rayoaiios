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
