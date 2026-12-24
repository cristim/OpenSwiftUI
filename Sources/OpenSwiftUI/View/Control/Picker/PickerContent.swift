// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// The options of a picker, each tagged with its selection value.
// GUESS: availability, here and on the types below.
@available(OpenSwiftUI_v6_0, *)
@MainActor
@preconcurrency
public protocol PickerContent<SelectionValue> {
    associatedtype SelectionValue: Hashable
    associatedtype _IdentifiedView: View

    var _identifiedView: _IdentifiedView { get }
}

/// One option of a picker: a value and the view that stands for it.
@available(OpenSwiftUI_v6_0, *)
public struct PickerOption<Value: Hashable, Content: View>: PickerContent {
    public typealias SelectionValue = Value

    private let value: Value
    private let content: Content

    nonisolated public init(value: Value, @ViewBuilder content: () -> Content) {
        self.value = value
        self.content = content()
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, value: Value) where Content == Text {
        self.init(value: value) { Text(titleKey) }
    }

    // GUESS: content made of several views becomes several options with the same value.
    public var _identifiedView: some View {
        content.tag(value)
    }
}

/// Constructs the options of a picker in source order.
@available(OpenSwiftUI_v6_0, *)
@resultBuilder
public struct PickerBuilder<SelectionValue: Hashable> {
    @_alwaysEmitIntoClient
    public static func buildExpression<Content: PickerContent>(
        _ content: Content
    ) -> Content where Content.SelectionValue == SelectionValue {
        content
    }

    @_alwaysEmitIntoClient
    public static func buildBlock<Content: PickerContent>(_ content: Content) -> Content {
        content
    }

    // `buildExpression` has already checked the selection type of every element.
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    public static func buildBlock<each Content: PickerContent>(
        _ content: repeat each Content
    ) -> _TuplePickerContent<SelectionValue, (repeat each Content)> {
        _TuplePickerContent((repeat each content))
    }
}

/// Several options written one after another.
@available(OpenSwiftUI_v6_0, *)
@frozen
public struct _TuplePickerContent<SelectionValue: Hashable, T>: PickerContent {
    public var value: T

    @inlinable
    nonisolated internal init(_ value: T) {
        self.value = value
    }

    public var _identifiedView: some View {
        let views = Mirror(reflecting: value).children.compactMap { child in
            (child.value as? any PickerContent).map { Self.view(of: $0) }
        }
        return ForEach(views.indices, id: \.self) { views[$0] }
    }

    private static func view<C: PickerContent>(of content: C) -> AnyView {
        AnyView(content._identifiedView)
    }
}

@available(OpenSwiftUI_v6_0, *)
extension ForEach: PickerContent where Content: PickerContent {
    public typealias SelectionValue = Content.SelectionValue

    public var _identifiedView: ForEach<Data, ID, Content._IdentifiedView> {
        ForEach<Data, ID, Content._IdentifiedView>(self) { $0._identifiedView }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension ForEach where Content: PickerContent {
    /// Creates the picker options of each element, identified by the key path.
    nonisolated public init<V>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @PickerBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.SelectionValue {
        self.init(data, idGenerator: .keyPath(id), content: content)
    }
}

@available(OpenSwiftUI_v6_0, *)
extension ForEach where ID == Data.Element.ID, Content: PickerContent, Data.Element: Identifiable {
    /// Creates the picker options of each identifiable element.
    nonisolated public init<V>(
        _ data: Data,
        @PickerBuilder<V> content: @escaping (Data.Element) -> Content
    ) where V == Content.SelectionValue {
        self.init(data, idGenerator: .keyPath(\.id), content: content)
    }
}
