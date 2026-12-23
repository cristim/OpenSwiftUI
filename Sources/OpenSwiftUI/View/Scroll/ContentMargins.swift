// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import Foundation
public import OpenSwiftUICore

/// The part of a view that content margins apply to.
@available(OpenSwiftUI_v5_0, *)
public struct ContentMarginPlacement: Sendable {
    fileprivate enum Role {
        case automatic
        case scrollContent
        case scrollIndicators
    }

    fileprivate var role: Role

    /// The content and the scroll indicators.
    public static var automatic: ContentMarginPlacement { .init(role: .automatic) }

    /// The scrolled content, but not the scroll indicators.
    public static var scrollContent: ContentMarginPlacement { .init(role: .scrollContent) }

    /// The scroll indicators, but not the scrolled content.
    public static var scrollIndicators: ContentMarginPlacement { .init(role: .scrollIndicators) }
}

/// The margins set for each placement. Edges without a margin are nil.
struct ContentMargins: Equatable {
    fileprivate var automatic = OptionalEdgeInsets()
    fileprivate var scrollContent = OptionalEdgeInsets()
    fileprivate var scrollIndicators = OptionalEdgeInsets()

    fileprivate mutating func set(_ insets: OptionalEdgeInsets, edges: Edge.Set, for placement: ContentMarginPlacement) {
        let margins: WritableKeyPath<ContentMargins, OptionalEdgeInsets> = switch placement.role {
        case .automatic: \.automatic
        case .scrollContent: \.scrollContent
        case .scrollIndicators: \.scrollIndicators
        }
        for edge in Edge.allCases where edges.contains(Edge.Set(edge)) {
            self[keyPath: margins][edge] = insets[edge]
        }
    }

    func contentInsets(layoutDirection: LayoutDirection) -> NSEdgeInsets {
        resolve(scrollContent, layoutDirection: layoutDirection)
    }

    func indicatorInsets(layoutDirection: LayoutDirection) -> NSEdgeInsets {
        resolve(scrollIndicators, layoutDirection: layoutDirection)
    }

    /// A margin for the specific placement wins over an automatic one.
    private func resolve(_ specific: OptionalEdgeInsets, layoutDirection: LayoutDirection) -> NSEdgeInsets {
        func margin(_ edge: Edge) -> CGFloat { specific[edge] ?? automatic[edge] ?? 0 }
        let isRightToLeft = layoutDirection == .rightToLeft
        return NSEdgeInsets(
            top: margin(.top),
            left: margin(isRightToLeft ? .trailing : .leading),
            bottom: margin(.bottom),
            right: margin(isRightToLeft ? .leading : .trailing)
        )
    }
}

private struct ContentMarginsKey: EnvironmentKey {
    static let defaultValue = ContentMargins()
}

extension EnvironmentValues {
    var contentMargins: ContentMargins {
        get { self[ContentMarginsKey.self] }
        set { self[ContentMarginsKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Sets the margins of scrollable views in this hierarchy.
    ///
    /// A modifier overrides those higher up in the hierarchy that have the same placement.
    nonisolated public func contentMargins(
        _ edges: Edge.Set = .all,
        _ insets: EdgeInsets,
        for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        settingContentMargins(OptionalEdgeInsets(insets, edges: edges), edges: edges, for: placement)
    }

    /// Sets the margins of scrollable views in this hierarchy, or their default margins when `length` is nil.
    nonisolated public func contentMargins(
        _ edges: Edge.Set = .all,
        _ length: CGFloat?,
        for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        settingContentMargins(OptionalEdgeInsets(length, edges: edges), edges: edges, for: placement)
    }

    /// Sets the margins of all edges of scrollable views in this hierarchy.
    nonisolated public func contentMargins(
        _ length: CGFloat,
        for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        contentMargins(.all, length, for: placement)
    }

    nonisolated private func settingContentMargins(
        _ insets: OptionalEdgeInsets,
        edges: Edge.Set,
        for placement: ContentMarginPlacement
    ) -> some View {
        transformEnvironment(\.contentMargins) { $0.set(insets, edges: edges, for: placement) }
    }
}
#endif
