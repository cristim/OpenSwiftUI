// Copyright (C) 2026 Lubos Dolezel

public import Foundation
public import OpenSwiftUICore

/// What a preview tool reads from a ``PreviewProvider`` without knowing the type of its previews.
@available(OpenSwiftUI_v1_0, *)
@MainActor
@preconcurrency
public protocol _PreviewProvider {
    static var _previews: Any { get }
    static var _platform: PreviewPlatform? { get }
}

/// A type whose views a development tool shows as previews.
@available(OpenSwiftUI_v1_0, *)
@MainActor
@preconcurrency
public protocol PreviewProvider: _PreviewProvider {
    associatedtype Previews: View

    /// The views to show, one preview for each.
    @ViewBuilder
    static var previews: Previews { get }

    /// The platform to show the previews on, or nil to let the tool choose it.
    static var platform: PreviewPlatform? { get }
}

@available(OpenSwiftUI_v1_0, *)
extension PreviewProvider {
    public static var platform: PreviewPlatform? { nil }
    public static var _previews: Any { previews }
    public static var _platform: PreviewPlatform? { platform }
}

/// The platforms a provider can ask for.
@available(OpenSwiftUI_v1_0, *)
public enum PreviewPlatform: Sendable {
    case iOS
    case macOS
    case tvOS
    case watchOS
}

/// The size of the container of a preview.
@available(OpenSwiftUI_v1_0, *)
public enum PreviewLayout: Sendable {
    /// The view is shown in a device.
    case device
    /// The container has the size the view asks for.
    case sizeThatFits
    /// The container has this size.
    case fixed(width: CGFloat, height: CGFloat)
}

@available(OpenSwiftUI_v1_0, *)
@usableFromInline
struct PreviewLayoutTraitKey: _ViewTraitKey {
    @usableFromInline
    static var defaultValue: PreviewLayout { .device }
}

@available(*, unavailable)
extension PreviewLayoutTraitKey: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Sets the size of the container of this view in a preview. It has no effect anywhere else.
    @inlinable
    nonisolated public func previewLayout(_ value: PreviewLayout) -> some View {
        _trait(PreviewLayoutTraitKey.self, value)
    }
}
