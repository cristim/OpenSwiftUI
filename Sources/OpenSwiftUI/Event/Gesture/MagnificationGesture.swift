//
//  MagnificationGesture.swift
//  OpenSwiftUI

public import Foundation
@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

// MARK: - MagnificationGesture

/// A gesture that recognizes a magnification motion and tracks its amount.
///
/// The value is the scale of the pinch: it starts at 1, grows as the fingers
/// move apart and shrinks as they move together.
///
///     Circle()
///         .gesture(MagnificationGesture().onChanged { scale = $0 })
///
/// The gesture only recognizes where the windowing system delivers
/// magnification events.
@available(OpenSwiftUI_v1_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct MagnificationGesture: PrimitiveGesture, PubliclyPrimitiveGesture, Gesture {
    public typealias Value = CGFloat

    /// The change of scale that is needed before the gesture starts.
    public var minimumScaleDelta: CGFloat

    /// Creates a magnification gesture.
    ///
    /// - Parameter minimumScaleDelta: The change of scale that is needed
    ///   before the gesture starts.
    public init(minimumScaleDelta: CGFloat = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }

    private struct StateType: GestureStateProtocol {
        var isRecognized = false
    }

    nonisolated public static func _makeGesture(
        gesture: _GraphValue<MagnificationGesture>,
        inputs: _GestureInputs
    ) -> _GestureOutputs<CGFloat> {
        makeGesture(gesture: gesture, inputs: inputs)
    }

    package var internalBody: some Gesture<CGFloat> {
        let minimumScaleDelta = minimumScaleDelta
        // The backends send rotate events along with every pinch.
        let listener = EventListener<MagnifyEvent>(ignoresOtherEvents: true)
        return StateType.gesture(content: listener) { state, phase in
            switch phase {
            case .possible:
                return .possible(nil)
            case let .active(event), let .ended(event):
                let scale = event.initialScale + event.scaleDelta
                state.isRecognized = state.isRecognized || abs(scale - 1) >= minimumScaleDelta
                guard state.isRecognized else {
                    return phase.isEnded ? .failed : .possible(nil)
                }
                return phase.withValue(scale)
            case .failed:
                return .failed
            }
        }
    }

    public typealias Body = Never
}

@available(*, unavailable)
extension MagnificationGesture: Sendable {}
