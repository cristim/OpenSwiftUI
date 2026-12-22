//
//  TableStyle.swift
//  OpenSwiftUI

#if os(macOS)
import CoreGraphics
public import OpenSwiftUICore

/// Describes the appearance of a table.
@available(OpenSwiftUI_v3_0, *)
@MainActor @preconcurrency
public protocol TableStyle {
    associatedtype Body: View

    @ViewBuilder
    func makeBody(configuration: Self.Configuration) -> Self.Body

    typealias Configuration = TableStyleConfiguration
}

/// The properties of a table.
@available(OpenSwiftUI_v3_0, *)
public struct TableStyleConfiguration {}

/// A table style with inset rows and selection highlights.
@available(OpenSwiftUI_v3_0, *)
public nonisolated struct InsetTableStyle: TableStyle {
    let alternatesRows: Bool?

    public init() {
        alternatesRows = nil
    }

    public init(alternatesRowBackgrounds: Bool) {
        alternatesRows = alternatesRowBackgrounds
    }

    // Table draws itself from the environment, so this is never called.
    @MainActor public func makeBody(configuration: Configuration) -> some View {
        EmptyView()
    }
}

@available(OpenSwiftUI_v3_0, *)
extension TableStyle where Self == InsetTableStyle {
    @_alwaysEmitIntoClient
    @MainActor @preconcurrency
    public static var inset: InsetTableStyle { .init() }

    @_alwaysEmitIntoClient
    @MainActor @preconcurrency
    public static func inset(alternatesRowBackgrounds: Bool) -> InsetTableStyle {
        .init(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Sets the style for tables within this view.
    nonisolated public func tableStyle<S>(_ style: S) -> some View where S: TableStyle {
        environment(\.insetTableStyle, style as? InsetTableStyle)
    }
}

@available(OpenSwiftUI_v3_0, *)
private struct InsetTableStyleKey: EnvironmentKey {
    static var defaultValue: InsetTableStyle? { nil }
}

extension EnvironmentValues {
    @available(OpenSwiftUI_v3_0, *)
    var insetTableStyle: InsetTableStyle? {
        get { self[InsetTableStyleKey.self] }
        set { self[InsetTableStyleKey.self] = newValue }
    }
}

/// What a table's style and row background setting decide about its layout.
@available(OpenSwiftUI_v3_0, *)
struct TableAppearance {
    let horizontalInset: CGFloat
    let alternatesRows: Bool

    init(style: InsetTableStyle?, alternatingRows: Bool?) {
        // An inset list pads its rows by 8 points, and each row its content by 8 more.
        horizontalInset = style == nil ? 0 : 16
        alternatesRows = alternatingRows ?? style?.alternatesRows ?? true
    }

    func columnWidths(_ columns: [TableColumnWidth], resized: [Int: CGFloat], available: CGFloat) -> [CGFloat] {
        TableColumnWidth.widths(columns, resized: resized, available: available - 2 * horizontalInset)
    }
}
#endif
