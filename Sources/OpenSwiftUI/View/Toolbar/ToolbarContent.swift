// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import OpenAttributeGraphShims
public import OpenSwiftUICore

/// The content presented in a toolbar.
@available(OpenSwiftUI_v2_0, *)
@MainActor
@preconcurrency
public protocol ToolbarContent {
    associatedtype Body: ToolbarContent

    @ToolbarContentBuilder
    var body: Body { get }

    static func _makeToolbar(content: _GraphValue<Self>, inputs: _ToolbarInputs) -> _ToolbarOutputs

    static func _makeContent(content: _GraphValue<Self>, inputs: _GraphInputs, resolved: inout _ToolbarItemList)
}

// The toolbar modifier does not call these two: it resolves a content through
// its body with `toolbarElements(_:)`. They are the witnesses of the content
// types compiled outside this module, and resolve a content the same way.
@available(OpenSwiftUI_v2_0, *)
extension ToolbarContent {
    public static func _makeToolbar(content: _GraphValue<Self>, inputs: _ToolbarInputs) -> _ToolbarOutputs {
        var items = _ToolbarItemList()
        _makeContent(content: content, inputs: inputs.base, resolved: &items)
        return _ToolbarOutputs(items: items)
    }

    public static func _makeContent(
        content: _GraphValue<Self>, inputs: _GraphInputs, resolved: inout _ToolbarItemList
    ) {
        resolved.elements.append(contentsOf: toolbarElements(content.value.value))
    }

    @available(OpenSwiftUI_v7_0, *)
    nonisolated public func sharedBackgroundVisibility(_ visibility: Visibility) -> some ToolbarContent {
        SharedBackgroundVisibilityToolbarContent(content: self, visibility: visibility)
    }
}

/// The inputs from which a toolbar is made.
@available(OpenSwiftUI_v2_0, *)
public struct _ToolbarInputs {
    var base: _GraphInputs
}

/// The toolbar made from a content.
@available(OpenSwiftUI_v2_0, *)
public struct _ToolbarOutputs {
    var items: _ToolbarItemList
}

/// The items resolved from toolbar contents.
@available(OpenSwiftUI_v2_0, *)
public struct _ToolbarItemList {
    var elements: [ToolbarElement] = []
}

@available(OpenSwiftUI_v2_0, *)
extension ToolbarContent where Body == Never {
    public var body: Never { preconditionFailure("Primitive toolbar content has no body") }
}

@available(OpenSwiftUI_v2_0, *)
extension Never: ToolbarContent {}

@available(OpenSwiftUI_v2_0, *)
public struct ToolbarItemPlacement: Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case automatic
        case navigation
        case primaryAction
        case destructiveAction
        case confirmationAction
        case secondaryAction
        case status
        case keyboard
        case topBarLeading
        case topBarTrailing
        case navigationBarLeading
        case navigationBarTrailing
        case bottomBar
        case title
    }

    let kind: Kind

    public static let automatic = Self(kind: .automatic)
    public static let navigation = Self(kind: .navigation)
    public static let primaryAction = Self(kind: .primaryAction)
    public static let destructiveAction = Self(kind: .destructiveAction)
    public static let confirmationAction = Self(kind: .confirmationAction)

    @available(OpenSwiftUI_v4_0, *)
    public static var secondaryAction: ToolbarItemPlacement { Self(kind: .secondaryAction) }
    public static var status: ToolbarItemPlacement { Self(kind: .status) }
    @available(OpenSwiftUI_v3_0, *)
    public static var keyboard: ToolbarItemPlacement { Self(kind: .keyboard) }
    public static var topBarLeading: ToolbarItemPlacement { Self(kind: .topBarLeading) }
    public static var topBarTrailing: ToolbarItemPlacement { Self(kind: .topBarTrailing) }
    public static var navigationBarLeading: ToolbarItemPlacement { Self(kind: .navigationBarLeading) }
    public static var navigationBarTrailing: ToolbarItemPlacement { Self(kind: .navigationBarTrailing) }
    public static var bottomBar: ToolbarItemPlacement { Self(kind: .bottomBar) }
    @_spi(Private)
    public static var _title: ToolbarItemPlacement { Self(kind: .title) }
}

@available(OpenSwiftUI_v7_0, *)
private nonisolated struct SharedBackgroundVisibilityToolbarContent<Content: ToolbarContent>:
    ToolbarContent, PrimitiveToolbarContent {
    typealias Body = Never

    let content: Content
    let visibility: Visibility

    @MainActor
    func elements() -> [ToolbarElement] {
        toolbarElements(content).map { element in
            var copy = element
            copy.sharedBackgroundVisibility = copy.sharedBackgroundVisibility ?? visibility
            return copy
        }
    }
}

/// A view and its placement in a toolbar.
@available(OpenSwiftUI_v2_0, *)
public nonisolated struct ToolbarItem<ID, Content: View> {
    let id: ID
    let placement: ToolbarItemPlacement
    // There is no customization palette to add a hidden item from.
    let showsByDefault: Bool
    let content: Content
}

@available(OpenSwiftUI_v2_0, *)
extension ToolbarItem where ID == Void {
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        id = ()
        self.placement = placement
        showsByDefault = true
        self.content = content()
    }
}

@available(OpenSwiftUI_v2_0, *)
extension ToolbarItem where ID == String {
    public init(
        id: String,
        placement: ToolbarItemPlacement = .automatic,
        showsByDefault: Bool,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        self.placement = placement
        self.showsByDefault = showsByDefault
        self.content = content()
    }
}

@available(OpenSwiftUI_v2_0, *)
extension ToolbarItem: ToolbarContent, PrimitiveToolbarContent {
    public typealias Body = Never

    @MainActor
    func elements() -> [ToolbarElement] {
        guard showsByDefault else {
            return []
        }
        let view = _VariadicView.Tree(FirstViewRoot()) { content }
        return [ToolbarElement(id: id as? String, placement: placement, view: AnyView(view))]
    }
}

// As on macOS, an item shows only the first view of its content. An EmptyView
// or a false `if` is no view.
private struct FirstViewRoot: _VariadicView.UnaryViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        children.first
    }
}

/// A group of views sharing a toolbar placement.
@available(OpenSwiftUI_v2_0, *)
public nonisolated struct ToolbarItemGroup<Content: View> {
    let placement: ToolbarItemPlacement
    let content: Content

    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }
}

@available(OpenSwiftUI_v2_0, *)
extension ToolbarItemGroup: ToolbarContent, PrimitiveToolbarContent {
    public typealias Body = Never

    @MainActor
    func elements() -> [ToolbarElement] {
        [ToolbarElement(placement: placement, view: AnyView(HStack(spacing: 8) { content }))]
    }
}

/// Toolbar content assembled from multiple builder expressions.
@available(OpenSwiftUI_v2_0, *)
public nonisolated struct TupleToolbarContent<T> {
    private let value: T

    public init(_ value: T) {
        self.value = value
    }
}

@available(OpenSwiftUI_v2_0, *)
extension TupleToolbarContent: ToolbarContent, PrimitiveToolbarContent {
    public typealias Body = Never

    @MainActor
    func elements() -> [ToolbarElement] {
        let tuple = Mirror(reflecting: value)
        guard tuple.displayStyle == .tuple else {
            return (value as? any ToolbarContent).map { toolbarElements($0) } ?? []
        }
        return tuple.children.flatMap { child in
            (child.value as? any ToolbarContent).map { toolbarElements($0) } ?? []
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
@resultBuilder
public struct ToolbarContentBuilder {
    public static func buildBlock() -> some ToolbarContent {
        TupleToolbarContent(())
    }

    public static func buildBlock<Content>(_ content: Content) -> some ToolbarContent where Content: ToolbarContent {
        content
    }

    public static func buildBlock<First, Second, each Rest>(
        _ first: First, _ second: Second, _ rest: repeat each Rest
    ) -> TupleToolbarContent<(First, Second, repeat each Rest)>
    where First: ToolbarContent, Second: ToolbarContent, repeat each Rest: ToolbarContent {
        TupleToolbarContent((first, second, repeat each rest))
    }

    @available(OpenSwiftUI_v4_0, *)
    public static func buildIf<Content>(_ content: Content?) -> Content? where Content: ToolbarContent {
        content
    }

    @available(OpenSwiftUI_v4_0, *)
    public static func buildEither<TrueContent, FalseContent>(
        first: TrueContent
    ) -> _ConditionalToolbarContent<TrueContent, FalseContent>
    where TrueContent: ToolbarContent, FalseContent: ToolbarContent {
        .first(first)
    }

    @available(OpenSwiftUI_v4_0, *)
    public static func buildEither<TrueContent, FalseContent>(
        second: FalseContent
    ) -> _ConditionalToolbarContent<TrueContent, FalseContent>
    where TrueContent: ToolbarContent, FalseContent: ToolbarContent {
        .second(second)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension Optional: ToolbarContent, PrimitiveToolbarContent where Wrapped: ToolbarContent {
    public typealias Body = Never

    @MainActor
    func elements() -> [ToolbarElement] {
        map(toolbarElements) ?? []
    }
}

@available(OpenSwiftUI_v4_0, *)
public nonisolated enum _ConditionalToolbarContent<TrueContent: ToolbarContent, FalseContent: ToolbarContent>:
    ToolbarContent, PrimitiveToolbarContent {
    public typealias Body = Never

    case first(TrueContent)
    case second(FalseContent)

    @MainActor
    func elements() -> [ToolbarElement] {
        switch self {
        case let .first(content): toolbarElements(content)
        case let .second(content): toolbarElements(content)
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
struct ToolbarElement {
    var id: String?
    let placement: ToolbarItemPlacement
    let view: AnyView
    var sharedBackgroundVisibility: Visibility? = nil
}

@available(OpenSwiftUI_v2_0, *)
@MainActor
private protocol PrimitiveToolbarContent {
    func elements() -> [ToolbarElement]
}

@available(OpenSwiftUI_v2_0, *)
@MainActor
func toolbarElements(_ content: any ToolbarContent) -> [ToolbarElement] {
    if let primitive = content as? any PrimitiveToolbarContent {
        return primitive.elements()
    }
    return toolbarElements(content.body)
}
#endif
