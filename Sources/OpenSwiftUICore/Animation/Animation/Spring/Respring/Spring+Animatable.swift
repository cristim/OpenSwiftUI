// Copyright (C) 2026 Darling contributors

public import Foundation

@available(OpenSwiftUI_v5_0, *)
extension Spring {
    /// Where a value that the spring pulls from `fromValue` to `toValue` is after
    /// `time` seconds.
    public func value<V>(
        fromValue: V,
        toValue: V,
        initialVelocity: V,
        time: TimeInterval
    ) -> V where V: Animatable {
        let from = fromValue.animatableData
        var result = toValue
        result.animatableData = from + value(
            target: toValue.animatableData - from,
            initialVelocity: initialVelocity.animatableData,
            time: time
        )
        return result
    }

    /// How fast a value that the spring pulls from `fromValue` to `toValue`
    /// changes after `time` seconds.
    public func velocity<V>(
        fromValue: V,
        toValue: V,
        initialVelocity: V,
        time: TimeInterval
    ) -> V where V: Animatable {
        var result = toValue
        result.animatableData = velocity(
            target: toValue.animatableData - fromValue.animatableData,
            initialVelocity: initialVelocity.animatableData,
            time: time
        )
        return result
    }
}
