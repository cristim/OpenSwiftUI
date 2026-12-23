// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import Foundation
@_spi(Private)
public import OpenSwiftUICore

/// Chooses the size of a presentation, such as a sheet, from its content.
@available(OpenSwiftUI_v6_0, *)
public protocol PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize
}

/// The content of a presentation, for measuring.
@available(OpenSwiftUI_v6_0, *)
public struct PresentationSizingRoot {
    let measure: (ProposedViewSize) -> CGSize

    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        measure(proposal)
    }
}

@available(*, unavailable)
extension PresentationSizingRoot: Sendable {}

@available(OpenSwiftUI_v6_0, *)
public struct PresentationSizingContext {
    init() {}
}

@available(*, unavailable)
extension PresentationSizingContext: Sendable {}

/// Gives the presentation the ideal size of its content.
@available(OpenSwiftUI_v6_0, *)
public struct FittedPresentationSizing: PresentationSizing, Sendable {
    init() {}

    public func proposedSize(
        for root: PresentationSizingRoot,
        context: PresentationSizingContext
    ) -> ProposedViewSize {
        ProposedViewSize(root.sizeThatFits(.unspecified))
    }
}

@available(OpenSwiftUI_v6_0, *)
extension PresentationSizing where Self == FittedPresentationSizing {
    public static var fitted: FittedPresentationSizing { .init() }
}

@available(OpenSwiftUI_v6_0, *)
struct PresentationSizingKey: HostPreferenceKey {
    static var defaultValue: (any PresentationSizing)? { nil }

    static func reduce(value: inout (any PresentationSizing)?, nextValue: () -> (any PresentationSizing)?) {
        value = value ?? nextValue()
    }
}

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Sets how the sheet that contains this view chooses its size.
    nonisolated public func presentationSizing<S>(_ sizing: S) -> some View where S: PresentationSizing {
        preference(key: PresentationSizingKey.self, value: sizing)
    }
}
#endif
