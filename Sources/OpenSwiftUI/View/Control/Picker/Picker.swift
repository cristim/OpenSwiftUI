// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// A control that selects one value from a collection of tagged options.
@available(OpenSwiftUI_v1_0, *)
public struct Picker<Label: View, SelectionValue: Hashable, Content: View> {
    private let selection: Binding<SelectionValue>
    private let content: Content
    private let label: Label

    nonisolated public init(
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.selection = selection
        self.content = content()
        self.label = label()
    }

    /// Creates a picker from a custom label value and its options.
    @available(*, deprecated, message: "Use init(selection:content:label:) instead.")
    nonisolated public init(
        selection: Binding<SelectionValue>,
        label: Label,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { label }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension Picker {
    nonisolated public init<C: PickerContent, F: View>(
        selection: Binding<SelectionValue>,
        @PickerBuilder<SelectionValue> content: () -> C,
        @ViewBuilder label: () -> Label,
        @ViewBuilder footer: () -> F
    ) where Content == PickerBuilder<SelectionValue>.ContentWithFooter<C, F> {
        self.selection = selection
        self.content = PickerBuilder.ContentWithFooter(content: content(), footer: footer())
        self.label = label()
    }
}

@available(OpenSwiftUI_v1_0, *)
extension Picker: View {
    public var body: some View {
        _VariadicView.Tree(PickerOptions(selection: selection, label: label)) {
            content
        }
        #if os(macOS)
        .modifier(UnsupportedInMenus())
        #endif
    }
}

@available(OpenSwiftUI_v1_0, *)
extension Picker where Label == Text {
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content) { Text(title) }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct PickerOptions<Label: View, Selection: Hashable>: _VariadicView.UnaryViewRoot {
    var selection: Binding<Selection>
    var label: Label

    func body(children: _VariadicView.Children) -> some View {
        ResolvedPicker(selection: selection, label: label, children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ResolvedPicker<Label: View, Selection: Hashable> {
    @Environment(\.pickerStyle) private var style
    var selection: Binding<Selection>
    var label: Label
    var children: _VariadicView.Children

    nonisolated init(selection: Binding<Selection>, label: Label, children: _VariadicView.Children) {
        self.selection = selection
        self.label = label
        self.children = children
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ResolvedPicker: View {
    var body: some View {
        style.makePicker(selection: selection, label: AnyView(label), children: children)
    }
}

@available(OpenSwiftUI_v6_0, *)
extension PickerBuilder {
    /// The options of a picker followed by a footer.
    public struct ContentWithFooter<Content: PickerContent, Footer: View>: View {
        private let content: Content
        private let footer: Footer

        nonisolated init(content: Content, footer: Footer) {
            self.content = content
            self.footer = footer
        }

        public var body: some View {
            content._identifiedView
            footer._trait(PickerFooterTraitKey.self, true)
        }
    }
}

struct PickerFooterTraitKey: _ViewTraitKey {
    static var defaultValue: Bool { false }
}
