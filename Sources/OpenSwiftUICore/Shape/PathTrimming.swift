// Copyright (C) 2026 Darling contributors

public import OpenCoreGraphicsShims

extension Path {
    /// A part of a path, by the length of its lines and curves. The lines that close subpaths count too.
    ///
    /// - Parameters:
    ///   - elements: The elements of the whole path.
    ///   - from: The fraction of the length where the part starts.
    ///   - to: The fraction of the length where the part ends.
    static func trim(_ elements: [Element], from: CGFloat, to: CGFloat) -> [Element] {
        var total: CGFloat = 0
        forEachSegment(of: elements) { segment, _, _ in total += segment.length }
        let start = from <= 0 ? 0 : from * total
        let end = to >= 1 ? CGFloat.infinity : to * total
        // Rounding must not leave an empty piece of a line or curve that the part only touches.
        let tolerance = total * 1e-9

        var result: [Element] = []
        var position: CGFloat = 0
        /// Whether the result ends where the next segment starts, and whether it has the whole subpath so far.
        var isConnected = false, isWhole = false
        forEachSegment(of: elements) { segment, isFirst, closes in
            let length = segment.length
            defer { position += length }
            if isFirst {
                isConnected = false
                isWhole = true
            }
            let startsInside = position >= start - tolerance, endsInside = position + length <= end + tolerance
            if length > 0 {
                guard position + length > start + tolerance, position < end - tolerance else {
                    isConnected = false
                    isWhole = false
                    return
                }
                let part = segment.part(
                    from: startsInside ? 0 : segment.fraction(at: start - position),
                    to: endsInside ? 1 : segment.fraction(at: end - position)
                )
                if !isConnected { result.append(.move(to: part.start)) }
                result.append(part.element)
                isConnected = endsInside
            }
            isWhole = isWhole && startsInside && endsInside
            if closes, isWhole, isConnected { result.append(.closeSubpath) }
        }
        return result
    }

    /// Calls the body with each line and curve, whether it is the first of a subpath and whether it closes one.
    private static func forEachSegment(of elements: [Element], _ body: (Segment, _ isFirst: Bool, _ closes: Bool) -> Void) {
        var start = CGPoint.zero, current = CGPoint.zero, isFirst = true
        for element in elements {
            var closes = false
            let segment: Segment
            switch element {
            case let .move(to: end):
                start = end
                current = end
                isFirst = true
                continue
            case let .line(to: end):
                segment = Segment(start: current, end: end)
            case let .quadCurve(to: end, control: control):
                segment = Segment(
                    start: current, control1: .lerp(current, control, 2 / 3), control2: .lerp(end, control, 2 / 3), end: end
                )
            case let .curve(to: end, control1: control1, control2: control2):
                segment = Segment(start: current, control1: control1, control2: control2, end: end)
            case .closeSubpath:
                segment = Segment(start: current, end: start)
                closes = true
            }
            body(segment, isFirst, closes)
            current = segment.end
            isFirst = false
        }
    }
}

/// A line or a cubic curve.
private struct Segment {
    var start: CGPoint, control1: CGPoint, control2: CGPoint, end: CGPoint, isLine: Bool

    init(start: CGPoint, end: CGPoint) {
        self.start = start
        control1 = start
        control2 = end
        self.end = end
        isLine = true
    }

    init(start: CGPoint, control1: CGPoint, control2: CGPoint, end: CGPoint) {
        self.start = start
        self.control1 = control1
        self.control2 = control2
        self.end = end
        isLine = false
    }

    var element: Path.Element {
        isLine ? .line(to: end) : .curve(to: end, control1: control1, control2: control2)
    }

    var length: CGFloat {
        guard !isLine else { return start.distance(to: end) }
        var length: CGFloat = 0
        forEachChord { chord, _ in
            length += chord
            return true
        }
        return length
    }

    /// The parameter of the point that is a length away from the start.
    func fraction(at target: CGFloat) -> CGFloat {
        guard !isLine else { return target / length }
        var length: CGFloat = 0, fraction: CGFloat = 1
        forEachChord { chord, index in
            guard length + chord < target else {
                fraction = (CGFloat(index) + (chord > 0 ? (target - length) / chord : 0)) / Self.chords
                return false
            }
            length += chord
            return true
        }
        return fraction
    }

    private static let chords: CGFloat = 64

    /// Calls the body with the lengths of the chords between evenly spaced parameters, until it returns false.
    private func forEachChord(_ body: (CGFloat, Int) -> Bool) {
        var last = start
        for index in 0 ..< Int(Self.chords) {
            let point = split(at: CGFloat(index + 1) / Self.chords).0.end
            guard body(last.distance(to: point), index) else { return }
            last = point
        }
    }

    func part(from: CGFloat, to: CGFloat) -> Segment {
        var part = self
        if to < 1 { part = part.split(at: to).0 }
        if from > 0 { part = part.split(at: from / to).1 }
        return part
    }

    private func split(at t: CGFloat) -> (Segment, Segment) {
        if isLine {
            let middle = CGPoint.lerp(start, end, t)
            return (Segment(start: start, end: middle), Segment(start: middle, end: end))
        }
        let a = CGPoint.lerp(start, control1, t), b = CGPoint.lerp(control1, control2, t), c = CGPoint.lerp(control2, end, t)
        let ab = CGPoint.lerp(a, b, t), bc = CGPoint.lerp(b, c, t), middle = CGPoint.lerp(ab, bc, t)
        return (
            Segment(start: start, control1: a, control2: ab, end: middle),
            Segment(start: middle, control1: bc, control2: c, end: end)
        )
    }
}

private extension CGPoint {
    static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    func distance(to other: CGPoint) -> CGFloat {
        let x = other.x - x, y = other.y - y
        return (x * x + y * y).squareRoot()
    }
}
