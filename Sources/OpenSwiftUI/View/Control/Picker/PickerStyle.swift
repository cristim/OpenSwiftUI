// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

/// A type that specifies the appearance and interaction of pickers.
@available(OpenSwiftUI_v1_0, *)
public protocol PickerStyle {
    static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs

    static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs
}

@available(OpenSwiftUI_v1_0, *)
public struct _PickerValue<Style: PickerStyle, SelectionValue: Hashable> {
    fileprivate var style: Style
    fileprivate var selection: Binding<SelectionValue>
    fileprivate var label: AnyView
    fileprivate var currentValueLabel: AnyView?
    fileprivate var children: _VariadicView.Children
}

@available(OpenSwiftUI_v1_0, *)
private struct StyledPicker<Style: PickerStyle, Selection: Hashable> {
    var value: _PickerValue<Style, Selection>
}

@available(OpenSwiftUI_v1_0, *)
extension StyledPicker: PrimitiveView {
    nonisolated static func _makeView(view: _GraphValue<Self>, inputs: _ViewInputs) -> _ViewOutputs {
        Style._makeView(value: view[\.value], inputs: inputs)
    }

    nonisolated static func _makeViewList(view: _GraphValue<Self>, inputs: _ViewListInputs) -> _ViewListOutputs {
        Style._makeViewList(value: view[\.value], inputs: inputs)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension PickerStyle {
    @MainActor
    func makePicker<Selection: Hashable>(
        selection: Binding<Selection>,
        label: AnyView,
        currentValueLabel: AnyView?,
        children: _VariadicView.Children
    ) -> AnyView {
        AnyView(
            StyledPicker(
                value: _PickerValue(
                    style: self,
                    selection: selection,
                    label: label,
                    currentValueLabel: currentValueLabel,
                    children: children
                )
            )
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct PickerStyleKey: EnvironmentKey {
    static var defaultValue: any PickerStyle { MenuPickerStyle() }
}

@available(OpenSwiftUI_v1_0, *)
extension EnvironmentValues {
    var pickerStyle: any PickerStyle {
        get { self[PickerStyleKey.self] }
        set { self[PickerStyleKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    nonisolated public func pickerStyle<S: PickerStyle>(_ style: S) -> some View {
        environment(\.pickerStyle, style)
    }
}

/// A picker style that presents the options in a menu.
@available(OpenSwiftUI_v1_0, *)
public struct MenuPickerStyle: PickerStyle {
    public init() {}

    public static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs {
        MenuPicker<SelectionValue>._makeView(view: value[\.menu], inputs: inputs)
    }

    public static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        MenuPicker<SelectionValue>._makeViewList(view: value[\.menu], inputs: inputs)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension PickerStyle where Self == MenuPickerStyle {
    public static var menu: MenuPickerStyle { .init() }
}

/// The menu picker style with a pop-up button that has no border.
///
/// Guess: only the name is public; the button is drawn as with `BorderlessButtonStyle`.
@_spi(Private)
@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct BorderlessMenuPickerStyle: PickerStyle {
    public init() {}

    public static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs {
        MenuPicker<SelectionValue>._makeView(view: value[\.menu], inputs: inputs)
    }

    public static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        MenuPicker<SelectionValue>._makeViewList(view: value[\.menu], inputs: inputs)
    }
}

/// A picker style that displays the choices as segments in a row.
@available(OpenSwiftUI_v1_0, *)
public struct SegmentedPickerStyle: PickerStyle {
    public init() {}

    public static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs {
        ChoicePicker<SelectionValue>._makeView(view: value[\.segmented], inputs: inputs)
    }

    public static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        ChoicePicker<SelectionValue>._makeViewList(view: value[\.segmented], inputs: inputs)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { .init() }
}

@available(OpenSwiftUI_v1_0, *)
private struct HorizontalRadioGroupLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

@available(OpenSwiftUI_v1_0, *)
extension EnvironmentValues {
    var horizontalRadioGroupLayout: Bool {
        get { self[HorizontalRadioGroupLayoutKey.self] }
        set { self[HorizontalRadioGroupLayoutKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension View {
    /// Sets the style for radio groups within this view to display their items horizontally.
    nonisolated public func horizontalRadioGroupLayout() -> some View {
        environment(\.horizontalRadioGroupLayout, true)
    }
}

/// A picker style that displays the choices as mutually exclusive radio buttons.
@available(OpenSwiftUI_v1_0, *)
public struct RadioGroupPickerStyle: PickerStyle {
    public init() {}

    public static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs {
        ChoicePicker<SelectionValue>._makeView(view: value[\.radioGroup], inputs: inputs)
    }

    public static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        ChoicePicker<SelectionValue>._makeViewList(view: value[\.radioGroup], inputs: inputs)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension PickerStyle where Self == RadioGroupPickerStyle {
    public static var radioGroup: RadioGroupPickerStyle { .init() }
}

/// Shows every option in place, next to the other views of the container.
///
/// On macOS that is a group of radio buttons. Apple shows checked items inside a menu, which does not exist here yet.
@available(OpenSwiftUI_v2_0, *)
public struct InlinePickerStyle: PickerStyle {
    public init() {}

    public static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs {
        ChoicePicker<SelectionValue>._makeView(view: value[\.radioGroup], inputs: inputs)
    }

    public static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        ChoicePicker<SelectionValue>._makeViewList(view: value[\.radioGroup], inputs: inputs)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension PickerStyle where Self == InlinePickerStyle {
    public static var inline: InlinePickerStyle { .init() }
}

/// A picker style that presents the options in a scrollable wheel.
///
/// On macOS this falls back to the pop-up menu presentation.
@available(OpenSwiftUI_v1_0, *)
public struct WheelPickerStyle: PickerStyle {
    nonisolated public init() {}

    public static func _makeView<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewInputs
    ) -> _ViewOutputs {
        MenuPicker<SelectionValue>._makeView(view: value[\.menu], inputs: inputs)
    }

    public static func _makeViewList<SelectionValue: Hashable>(
        value: _GraphValue<_PickerValue<Self, SelectionValue>>, inputs: _ViewListInputs
    ) -> _ViewListOutputs {
        MenuPicker<SelectionValue>._makeViewList(view: value[\.menu], inputs: inputs)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension WheelPickerStyle: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension PickerStyle where Self == WheelPickerStyle {
    /// A picker style that presents the options in a scrollable wheel.
    public static var wheel: WheelPickerStyle { .init() }
}

@available(OpenSwiftUI_v1_0, *)
private struct ResolvedPickerOption<Selection: Hashable>: Identifiable {
    var id: AnyHashable { view.id }
    var view: _VariadicView.Children.Element
    var value: Selection
}

@available(OpenSwiftUI_v1_0, *)
extension _VariadicView.Children {
    fileprivate func pickerOptions<Selection: Hashable>(of _: Selection.Type) -> [ResolvedPickerOption<Selection>] {
        compactMap { child in
            guard !child[PickerFooterTraitKey.self] else { return nil }
            switch child[TagValueTraitKey<Selection>.self] {
            case let .tagged(value):
                return ResolvedPickerOption(view: child, value: value)
            case .untagged:
                return child.id(as: Selection.self).map { ResolvedPickerOption(view: child, value: $0) }
            }
        }
    }
}

// GUESS: Apple's footer placement is not documented; it follows the options here.
@available(OpenSwiftUI_v1_0, *)
private struct PickerFooter: View {
    var children: _VariadicView.Children

    var body: some View {
        ForEach(children.filter { $0[PickerFooterTraitKey.self] }) { $0 }
    }
}

@available(OpenSwiftUI_v1_0, *)
extension _PickerValue {
    fileprivate var segmented: ChoicePicker<SelectionValue> {
        ChoicePicker(selection: selection, label: label, children: children, presentation: .segmented)
    }

    fileprivate var radioGroup: ChoicePicker<SelectionValue> {
        ChoicePicker(selection: selection, label: label, children: children, presentation: .radioGroup)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ChoicePicker<Selection: Hashable>: View {
    enum Presentation {
        case segmented
        case radioGroup
    }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.labelsVisibility) private var labelsVisibility
    @Environment(\.horizontalRadioGroupLayout) private var horizontalRadioGroupLayout
    var selection: Binding<Selection>
    var label: AnyView
    var children: _VariadicView.Children
    var presentation: Presentation

    nonisolated init(
        selection: Binding<Selection>, label: AnyView,
        children: _VariadicView.Children, presentation: Presentation
    ) {
        self.selection = selection
        self.label = label
        self.children = children
        self.presentation = presentation
    }

    var body: some View {
        switch presentation {
        case .segmented:
            labeledChoices {
                HStack(spacing: 0) {
                    ForEach(children.pickerOptions(of: Selection.self)) { option in
                        let selected = option.value == selection.wrappedValue
                        optionButton(option, selected: selected) {
                            option.view
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(selected ? Color.accentColor.opacity(0.26) : Color.clear)
                        }
                    }
                }
                .background(Color.primary.opacity(0.09))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
        case .radioGroup:
            labeledChoices {
                if horizontalRadioGroupLayout {
                    HStack(spacing: 12) {
                        radioOptions
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        radioOptions
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var radioOptions: some View {
        ForEach(children.pickerOptions(of: Selection.self)) { option in
            let selected = option.value == selection.wrappedValue
            optionButton(option, selected: selected) {
                HStack(spacing: 6) {
                    Circle()
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.6))
                        .frame(width: 14, height: 14)
                        .overlay {
                            if selected {
                                Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                            }
                        }
                        .accessibilityHidden(true)
                    option.view
                }
            }
        }
    }

    private func labeledChoices<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if labelsVisibility != .hidden {
                if presentation == .segmented {
                    // As on macOS, a toolbar never shows this label.
                    StaticIf(in: ToolbarStyleContext(), then: { EmptyView() }, else: { label })
                } else {
                    label
                }
            }
            content()
                .opacity(isEnabled ? 1 : 0.5)
            PickerFooter(children: children)
        }
    }

    private func optionButton<Content: View>(
        _ option: ResolvedPickerOption<Selection>, selected: Bool, @ViewBuilder label: () -> Content
    ) -> some View {
        Button {
            if isEnabled {
                selection.wrappedValue = option.value
            }
        } label: {
            label().contentShape(Rectangle())
        }
        // Part of the picker, so no button style of the app applies.
        .environment(\.buttonStyles, [])
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
    }
}

@available(OpenSwiftUI_v1_0, *)
extension _PickerValue {
    fileprivate func makeMenu(isBordered: Bool) -> MenuPicker<SelectionValue> {
        MenuPicker(
            selection: selection,
            label: label,
            currentValueLabel: currentValueLabel,
            children: children,
            isBordered: isBordered
        )
    }
}

@available(OpenSwiftUI_v1_0, *)
extension _PickerValue where Style == MenuPickerStyle {
    fileprivate var menu: MenuPicker<SelectionValue> {
        makeMenu(isBordered: true)
    }
}

@available(OpenSwiftUI_v1_0, *)
extension _PickerValue where Style == WheelPickerStyle {
    fileprivate var menu: MenuPicker<SelectionValue> {
        makeMenu(isBordered: true)
    }
}

@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension _PickerValue where Style == BorderlessMenuPickerStyle {
    fileprivate var menu: MenuPicker<SelectionValue> {
        makeMenu(isBordered: false)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct MenuPicker<Selection: Hashable> {
    @State private var isPresented = false
    @Environment(\.isEnabled) private var isEnabled
    var selection: Binding<Selection>
    var label: AnyView
    var currentValueLabel: AnyView?
    var children: _VariadicView.Children
    var isBordered: Bool

    nonisolated init(
        selection: Binding<Selection>,
        label: AnyView,
        currentValueLabel: AnyView?,
        children: _VariadicView.Children,
        isBordered: Bool
    ) {
        self.selection = selection
        self.label = label
        self.currentValueLabel = currentValueLabel
        self.children = children
        self.isBordered = isBordered
    }
}

@available(OpenSwiftUI_v1_0, *)
extension MenuPicker: View {
    var body: some View {
        let options = children.pickerOptions(of: Selection.self)
        let hasFooter = children.contains { $0[PickerFooterTraitKey.self] }
        styled(
            Button {
                isPresented.toggle()
            } label: {
                HStack {
                    label
                    if let currentValueLabel {
                        currentValueLabel
                    } else if let selected = options.first(where: { $0.value == selection.wrappedValue }) {
                        selected.view
                    }
                    Image(systemName: "chevron.down")
                }
            }
        )
        .disabled(options.isEmpty && !hasFooter)
        .overlay(alignment: .topLeading) {
            if isEnabled && isPresented && (!options.isEmpty || hasFooter) {
                GeometryReader { anchor in
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(options) { option in
                            Button {
                                selection.wrappedValue = option.value
                                isPresented = false
                            } label: {
                                HStack {
                                    Image(systemName: "checkmark")
                                        .opacity(option.value == selection.wrappedValue ? 1 : 0)
                                    option.view
                                }
                            }
                            .environment(\.buttonStyles, [])
                        }
                        PickerFooter(children: children)
                    }
                    .padding(4)
                    .fixedSize()
                    .background(.background)
                    .offset(y: anchor.size.height)
                }
            }
        }
        .zIndex(isPresented ? 1 : 0)
        // The options are menu items: unlike other labels in a toolbar they keep their titles.
        .styleContext(.menu, in: .toolbar)
    }

    @ViewBuilder
    private func styled(_ button: some View) -> some View {
        #if os(tvOS)
        button
        #else
        if isBordered {
            button
        } else {
            button.buttonStyle(BorderlessButtonStyle())
        }
        #endif
    }
}
