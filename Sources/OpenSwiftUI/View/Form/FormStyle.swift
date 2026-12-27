// Copyright (C) 2026 Lubos Dolezel

public import OpenCoreGraphicsShims
public import OpenSwiftUICore

/// Defines the appearance and behavior of a form.
@available(OpenSwiftUI_v4_0, *)
@MainActor
@preconcurrency
public protocol FormStyle {
    associatedtype Body: View
    typealias Configuration = FormStyleConfiguration

    @ViewBuilder
    func makeBody(configuration: Configuration) -> Body
}

/// The content supplied to a form style.
@available(OpenSwiftUI_v4_0, *)
public struct FormStyleConfiguration {
    /// Type-erased form content.
    public nonisolated struct Content: View {
        fileprivate let view: AnyView

        @MainActor
        public var body: some View { view }
    }

    public let content: Content

    init<V: View>(content: V) {
        self.content = Content(view: AnyView(content))
    }
}

/// The default form presentation for this platform.
@available(OpenSwiftUI_v4_0, *)
public nonisolated struct AutomaticFormStyle: FormStyle {
    public init() {}

    @MainActor
    public func makeBody(configuration: Configuration) -> some View {
        AutomaticFormLayout(content: configuration.content)
    }
}

/// A scrolling form whose rows are organized into sections.
@available(OpenSwiftUI_v4_0, *)
public nonisolated struct GroupedFormStyle: FormStyle {
    public init() {}

    @MainActor
    public func makeBody(configuration: Configuration) -> some View {
        GroupedFormLayout(content: configuration.content)
    }
}

/// A form style without scrolling: the labels end, and the values start, at the same place in every row.
///
/// Use ``FormStyle/columns`` to construct this style.
@available(OpenSwiftUI_v4_0, *)
public nonisolated struct ColumnsFormStyle: FormStyle {
    public init() {}

    @MainActor
    public func makeBody(configuration: Configuration) -> some View {
        // Not `ColumnsFormLayout(spacing: 8) { }`: see VSplitView's use of _LayoutRoot.
        _VariadicView.Tree(_LayoutRoot(ColumnsFormLayout(spacing: 8))) {
            configuration.content.styleContext(ColumnsFormStyleContext())
        }
        .modifier(FormContentInsets(defaultInset: 0))
    }
}

@available(OpenSwiftUI_v4_0, *)
extension FormStyle where Self == AutomaticFormStyle {
    nonisolated public static var automatic: Self { .init() }
}

@available(OpenSwiftUI_v4_0, *)
extension FormStyle where Self == GroupedFormStyle {
    nonisolated public static var grouped: Self { .init() }
}

@available(OpenSwiftUI_v4_0, *)
extension FormStyle where Self == ColumnsFormStyle {
    /// A form style without scrolling, with a column of labels next to a column of values.
    @MainActor
    @preconcurrency
    public static var columns: ColumnsFormStyle { .init() }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Sets the style for forms in this view hierarchy.
    nonisolated public func formStyle<S: FormStyle>(_ style: S) -> some View {
        environment(\.formStyle, style)
    }

    /// Sets the content inset on the specified edges of forms in this hierarchy.
    nonisolated public func formInsets(_ edges: Edge.Set, _ amount: CGFloat) -> some View {
        transformEnvironment(\.formInsets) { insets in
            for edge in Edge.allCases where edges.contains(edge) {
                insets[edge] = amount
            }
        }
    }
}

@available(OpenSwiftUI_v4_0, *)
private struct FormStyleKey: EnvironmentKey {
    static var defaultValue: (any FormStyle)? { nil }
}

private struct FormInsetsKey: EnvironmentKey {
    static var defaultValue: OptionalEdgeInsets { .none }
}

@available(OpenSwiftUI_v4_0, *)
extension EnvironmentValues {
    var formStyle: (any FormStyle)? {
        get { self[FormStyleKey.self] }
        set { self[FormStyleKey.self] = newValue }
    }
}

extension EnvironmentValues {
    var formInsets: OptionalEdgeInsets {
        get { self[FormInsetsKey.self] }
        set { self[FormInsetsKey.self] = newValue }
    }
}
