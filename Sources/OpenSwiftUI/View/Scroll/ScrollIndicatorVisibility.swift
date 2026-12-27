// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
#endif
public import OpenSwiftUICore

/// The visibility of the scroll indicators of a view.
///
/// Pass a value of this type to ``View/scrollIndicators(_:axes:)``.
@available(OpenSwiftUI_v4_0, *)
public struct ScrollIndicatorVisibility: Equatable {
    var role: ScrollIndicatorRole

    /// The scrollable view decides.
    public static var automatic: ScrollIndicatorVisibility { .init(role: .automatic) }

    /// Shows the indicators, as far as the user's scroll bar setting does.
    public static var visible: ScrollIndicatorVisibility { .init(role: .visible) }

    /// Hides the indicators, unless the system shows them all the time, as it does for a mouse.
    ///
    /// Use ``never`` to hide them then too.
    public static var hidden: ScrollIndicatorVisibility { .init(role: .hidden) }

    /// Hides the indicators even where ``hidden`` does not.
    public static var never: ScrollIndicatorVisibility { .init(role: .never) }
}

@available(*, unavailable)
extension ScrollIndicatorVisibility: Sendable {}

enum ScrollIndicatorRole {
    case automatic
    case visible
    case hidden
    case never

    /// Whether a scroll view has a scroller.
    ///
    /// - Parameters:
    ///   - automatic: What the scroll view does by itself.
    ///   - isPersistent: Whether the system shows scrollers all the time, not only while scrolling.
    func hasScroller(automatic: Bool, isPersistent: Bool) -> Bool {
        switch self {
        case .automatic: automatic
        case .visible: true
        case .hidden: isPersistent
        case .never: false
        }
    }
}

#if os(macOS)
extension ScrollIndicatorRole {
    func hasScroller(automatic: Bool) -> Bool {
        hasScroller(automatic: automatic, isPersistent: NSScroller.preferredScrollerStyle() == .legacy)
    }
}
#endif

/// The visibility for each axis.
struct ScrollIndicatorRoles {
    var horizontal = ScrollIndicatorRole.automatic
    var vertical = ScrollIndicatorRole.automatic
}

private struct ScrollIndicatorRolesKey: EnvironmentKey {
    static let defaultValue = ScrollIndicatorRoles()
}

extension EnvironmentValues {
    var scrollIndicatorRoles: ScrollIndicatorRoles {
        get { self[ScrollIndicatorRolesKey.self] }
        set { self[ScrollIndicatorRolesKey.self] = newValue }
    }
}

extension View {
    /// Sets the visibility of the scroll indicators of scrollable views in this hierarchy.
    ///
    /// A scroll view does not pass the visibility for the axes it scrolls along to the
    /// scroll views inside it.
    ///
    ///     ScrollView {
    ///         ForEach(0 ..< 100) { Text("Row \($0)") }
    ///     }
    ///     .scrollIndicators(.never)
    ///
    /// - Parameters:
    ///   - visibility: The visibility of the indicators.
    ///   - axes: The axes it applies to.
    @available(OpenSwiftUI_v4_0, *)
    nonisolated public func scrollIndicators(
        _ visibility: ScrollIndicatorVisibility,
        axes: Axis.Set = [.vertical, .horizontal]
    ) -> some View {
        transformEnvironment(\.scrollIndicatorRoles) { roles in
            if axes.contains(.horizontal) { roles.horizontal = visibility.role }
            if axes.contains(.vertical) { roles.vertical = visibility.role }
        }
    }
}
