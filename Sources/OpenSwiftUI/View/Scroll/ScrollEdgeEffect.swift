// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore

/// The style of the effect a scroll view draws where its content meets one of its edges.
@available(OpenSwiftUI_v7_0, *)
public struct ScrollEdgeEffectStyle: Hashable, Sendable {
    private enum Role: Hashable {
        case automatic
        case hard
        case soft
    }

    private let role: Role

    /// The style the context chooses.
    public static var automatic: ScrollEdgeEffectStyle { .init(role: .automatic) }

    /// An effect with a sharp cutoff.
    public static var hard: ScrollEdgeEffectStyle { .init(role: .hard) }

    /// An effect that fades the content out.
    public static var soft: ScrollEdgeEffectStyle { .init(role: .soft) }
}

// Inferred from the names applications import: the style only changes the look of a bar over scrolled content.
@_spi(Private)
@available(OpenSwiftUI_v7_0, *)
public struct BarMagicPocketStyle: Sendable {
    public static var automatic: BarMagicPocketStyle { .init() }
}

@available(OpenSwiftUI_v7_0, *)
private struct ScrollEdgeEffectStylesKey: EnvironmentKey {
    static let defaultValue: [Edge: ScrollEdgeEffectStyle] = [:]
}

private struct DisabledScrollEdgeEffectsKey: EnvironmentKey {
    static let defaultValue: Edge.Set = []
}

private struct ScrollClipDisabledKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    @available(OpenSwiftUI_v7_0, *)
    var scrollEdgeEffectStyles: [Edge: ScrollEdgeEffectStyle] {
        get { self[ScrollEdgeEffectStylesKey.self] }
        set { self[ScrollEdgeEffectStylesKey.self] = newValue }
    }

    var disabledScrollEdgeEffects: Edge.Set {
        get { self[DisabledScrollEdgeEffectsKey.self] }
        set { self[DisabledScrollEdgeEffectsKey.self] = newValue }
    }

    var scrollClippingDisabled: Bool {
        get { self[ScrollClipDisabledKey.self] }
        set { self[ScrollClipDisabledKey.self] = newValue }
    }
}

// Globals are initialized once, so each gap is reported once.
private let scrollEdgeEffectReport: Void = Log.runtimeIssues("Scroll edge effects are not drawn.")

private let scrollClipReport: Void = Log.runtimeIssues("scrollClipDisabled has no effect: scroll views still clip their content.")

extension View {
    /// Sets the style of the edge effect of scroll views in this hierarchy, for the given edges.
    ///
    /// The style is recorded and no edge effect is drawn.
    @available(OpenSwiftUI_v7_0, *)
    nonisolated public func scrollEdgeEffectStyle(_ style: ScrollEdgeEffectStyle?, for edges: Edge.Set) -> some View {
        if let style, style != .automatic {
            _ = scrollEdgeEffectReport
        }
        return transformEnvironment(\.scrollEdgeEffectStyles) { styles in
            for edge in Edge.allCases where edges.contains(Edge.Set(edge)) {
                styles[edge] = style
            }
        }
    }

    /// Disables the edge effect of scroll views in this hierarchy.
    ///
    /// The value is recorded; no edge effect is drawn either way.
    @_spi(Private)
    @available(OpenSwiftUI_v7_0, *)
    nonisolated public func scrollEdgeEffectDisabled(_ disabled: Bool) -> some View {
        scrollEdgeEffectDisabled(disabled, for: .all)
    }

    /// Disables the edge effect of scroll views in this hierarchy, for the given edges.
    ///
    /// The value is recorded; no edge effect is drawn either way.
    @_spi(Private)
    @available(OpenSwiftUI_v7_0, *)
    nonisolated public func scrollEdgeEffectDisabled(_ disabled: Bool, for edges: Edge.Set) -> some View {
        transformEnvironment(\.disabledScrollEdgeEffects) { value in
            if disabled {
                value.formUnion(edges)
            } else {
                value.subtract(edges)
            }
        }
    }

    /// Sets whether scroll views in this hierarchy let their content draw outside their bounds.
    ///
    /// The value is recorded only: the content is still clipped.
    @available(OpenSwiftUI_v5_0, *)
    nonisolated public func scrollClipDisabled(_ disabled: Bool = true) -> some View {
        if disabled {
            _ = scrollClipReport
        }
        return environment(\.scrollClippingDisabled, disabled)
    }

    /// Returns the content unchanged: no pocket is drawn.
    @_spi(Private)
    @available(OpenSwiftUI_v7_0, *)
    nonisolated public func scrollPocketTag_v1(style: BarMagicPocketStyle) -> some View {
        self
    }
}
#endif
