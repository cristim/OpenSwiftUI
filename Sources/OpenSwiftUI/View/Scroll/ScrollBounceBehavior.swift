// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// How a scrollable view bounces when scrolling reaches the end of its content.
@available(OpenSwiftUI_v4_4, *)
public struct ScrollBounceBehavior: Sendable {
    enum Role {
        case automatic
        case always
        case basedOnSize
    }

    var role: Role

    /// The system's own behavior.
    public static var automatic: ScrollBounceBehavior { .init(role: .automatic) }

    /// Bounces whatever the size of the content.
    public static var always: ScrollBounceBehavior { .init(role: .always) }

    /// Bounces only when the content is larger than the scrollable view.
    public static var basedOnSize: ScrollBounceBehavior { .init(role: .basedOnSize) }
}

/// The behavior of each axis.
struct ScrollBounceBehaviors {
    var horizontal: Axis = .init()
    var vertical: Axis = .init()

    struct Axis {
        var always = false
        var basedOnSize = false

        func elasticity(contentLength: CGFloat, visibleLength: CGFloat) -> NSScrollView.Elasticity {
            if always { return .allowed }
            guard basedOnSize else { return .automatic }
            return contentLength > visibleLength ? .allowed : .none
        }
    }
}

private struct ScrollBounceBehaviorKey: EnvironmentKey {
    static let defaultValue = ScrollBounceBehaviors()
}

extension EnvironmentValues {
    var scrollBounceBehavior: ScrollBounceBehaviors {
        get { self[ScrollBounceBehaviorKey.self] }
        set { self[ScrollBounceBehaviorKey.self] = newValue }
    }
}

extension View {
    /// Sets how scrollable views in this hierarchy bounce along `axes`.
    @available(OpenSwiftUI_v4_4, *)
    nonisolated public func scrollBounceBehavior(
        _ behavior: ScrollBounceBehavior,
        axes: Axis.Set = [.vertical]
    ) -> some View {
        transformEnvironment(\.scrollBounceBehavior) { value in
            let axis = ScrollBounceBehaviors.Axis(
                always: behavior.role == .always,
                basedOnSize: behavior.role == .basedOnSize
            )
            if axes.contains(.horizontal) { value.horizontal = axis }
            if axes.contains(.vertical) { value.vertical = axis }
        }
    }
}
#endif
