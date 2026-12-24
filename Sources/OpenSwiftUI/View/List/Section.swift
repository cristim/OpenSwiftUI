// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// Groups related views with an optional header and footer.
@available(OpenSwiftUI_v1_0, *)
public struct Section<Parent, Content, Footer> {
    public typealias Body = Never

    private var header: Parent
    private var content: Content
    private var footer: Footer

    private init(header: Parent, content: Content, footer: Footer) {
        self.header = header
        self.content = content
        self.footer = footer
    }
}

@available(*, unavailable)
extension Section: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension Section: View, MultiView, PrimitiveView where Parent: View, Content: View, Footer: View {
    nonisolated public init(header: Parent, footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(header: header, content: content(), footer: footer)
    }

    @available(OpenSwiftUI_v3_0, *)
    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent,
                            @ViewBuilder footer: () -> Footer) {
        self.init(header: header(), content: content(), footer: footer())
    }

    nonisolated public static func _makeViewList(view: _GraphValue<Self>, inputs: _ViewListInputs) -> _ViewListOutputs {
        #if os(macOS)
        if inputs.base[CollectsMenuItemsInput.self] {
            Log.runtimeIssues("A Section in a menu isn't supported yet: only its buttons and dividers are shown")
        }
        #endif
        return _ViewListOutputs.groupViewList(parent: view[\.header], footer: view[\.footer].value, inputs: inputs) { _, inputs in
            Content.makeDebuggableViewList(view: view[\.content], inputs: inputs)
        }
    }

    @available(OpenSwiftUI_v2_0, *)
    nonisolated public static func _viewListCount(inputs: _ViewListCountInputs) -> Int? {
        _ViewListOutputs.groupViewListCount(inputs: inputs, contentType: Content.self, headerType: Parent.self,
                                            footerType: Footer.self)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension Section where Parent: View, Content: View, Footer == EmptyView {
    nonisolated public init(header: Parent, @ViewBuilder content: () -> Content) {
        self.init(header: header, content: content(), footer: EmptyView())
    }

    @available(OpenSwiftUI_v3_0, *)
    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) {
        self.init(header: header(), content: content(), footer: EmptyView())
    }
}

@available(OpenSwiftUI_v1_0, *)
extension Section where Parent == EmptyView, Content: View, Footer: View {
    nonisolated public init(footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(header: EmptyView(), content: content(), footer: footer)
    }

    @available(OpenSwiftUI_v3_0, *)
    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(header: EmptyView(), content: content(), footer: footer())
    }
}

@available(OpenSwiftUI_v3_0, *)
extension Section where Parent == EmptyView, Content: View, Footer == EmptyView {
    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.init(header: EmptyView(), content: content(), footer: EmptyView())
    }
}

@available(OpenSwiftUI_v3_0, *)
extension Section where Parent == Text, Content: View, Footer == EmptyView {
    nonisolated public init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(header: Text(title), content: content(), footer: EmptyView())
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(header: Text(title), content: content(), footer: EmptyView())
    }
}

@available(OpenSwiftUI_v6_0, *)
extension Section: PickerContent where Parent: View, Content: PickerContent, Footer: View {
    public typealias SelectionValue = Content.SelectionValue

    public var _identifiedView: some View {
        Section<Parent, Content._IdentifiedView, Footer>(
            header: header, content: content._identifiedView, footer: footer
        )
    }
}

@available(OpenSwiftUI_v6_0, *)
extension Section where Parent == EmptyView, Content: PickerContent, Footer == EmptyView {
    nonisolated public init<V>(@PickerBuilder<V> content: () -> Content) where V == Content.SelectionValue {
        self.init(header: EmptyView(), content: content(), footer: EmptyView())
    }
}
