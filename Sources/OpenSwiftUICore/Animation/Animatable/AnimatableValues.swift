//
//  AnimatableValues.swift
//  OpenSwiftUICore

// MARK: - AnimatableValues

/// A tuple of animatable values, which is itself animatable.
@available(OpenSwiftUI_v7_0, *)
@frozen
public struct AnimatableValues<each Value>: VectorArithmetic where repeat each Value: VectorArithmetic {
    /// The tuple of values.
    public var value: (repeat each Value)

    /// Creates a tuple of animatable values.
    public init(_ value: repeat each Value) {
        self.value = (repeat each value)
    }

    public static var zero: Self {
        Self(repeat (each Value).zero)
    }

    public static func + (lhs: Self, rhs: Self) -> Self {
        Self(repeat (each lhs.value) + (each rhs.value))
    }

    public static func - (lhs: Self, rhs: Self) -> Self {
        Self(repeat (each lhs.value) - (each rhs.value))
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        for (left, right) in repeat (each lhs.value, each rhs.value) {
            if left != right { return false }
        }
        return true
    }

    public mutating func scale(by rhs: Double) {
        value = (repeat (each value).scaled(by: rhs))
    }

    /// The dot-product of the tuple of animatable values with itself.
    public var magnitudeSquared: Double {
        var sum = 0.0
        for element in repeat each value {
            sum += element.magnitudeSquared
        }
        return sum
    }
}

@available(OpenSwiftUI_v7_0, *)
extension AnimatableValues: Sendable where repeat each Value: Sendable {}
