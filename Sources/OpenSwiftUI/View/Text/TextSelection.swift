// Copyright (C) 2026 Lubos Dolezel

@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
public import OpenSwiftUICore

#if os(macOS)
import AppKit
import Foundation
import OpenAttributeGraphShims
#endif

/// Controls whether text inside a view can be selected.
@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public protocol TextSelectability {
    static var allowsSelection: Bool { get }
}

@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct EnabledTextSelectability: TextSelectability {
    public static let allowsSelection = true

    @usableFromInline init() {}
}

@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct DisabledTextSelectability: TextSelectability {
    public static let allowsSelection = false

    @usableFromInline init() {}
}

@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension TextSelectability where Self == EnabledTextSelectability {
    @_alwaysEmitIntoClient public static var enabled: Self { .init() }
}

@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension TextSelectability where Self == DisabledTextSelectability {
    @_alwaysEmitIntoClient public static var disabled: Self { .init() }
}

@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension View {
    /// Sets whether users can select text in this view and its descendants.
    nonisolated public func textSelection<S: TextSelectability>(_ selectability: S) -> some View {
        modifier(TextSelectionModifier<S>())
    }
}

@available(OpenSwiftUI_v3_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
private struct TextSelectionModifier<Selection: TextSelectability>: PrimitiveViewModifier, ViewInputsModifier {
    nonisolated init() {}

    nonisolated static func _makeViewInputs(
        modifier _: _GraphValue<Self>,
        inputs: inout _ViewInputs
    ) {
        #if os(macOS)
        inputs[ExplicitTextSelectionInput.self] = true
        inputs[SelectableTextProviderInput.self] = Selection.allowsSelection ? AppKitSelectableText.self : nil
        #endif
    }
}

#if os(macOS)
private struct ExplicitTextSelectionInput: ViewInput {
    static let defaultValue = false
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    nonisolated func selectableTextByDefault() -> some View {
        modifier(DefaultTextSelectionModifier())
    }
}

@available(OpenSwiftUI_v3_0, *)
private struct DefaultTextSelectionModifier: PrimitiveViewModifier, ViewInputsModifier {
    nonisolated init() {}

    nonisolated static func _makeViewInputs(
        modifier _: _GraphValue<Self>, inputs: inout _ViewInputs
    ) {
        if !inputs[ExplicitTextSelectionInput.self] {
            inputs[SelectableTextProviderInput.self] = AppKitSelectableText.self
        }
    }
}

@available(OpenSwiftUI_v3_0, *)
private struct AppKitSelectableText: NSViewRepresentable, SelectableTextProvider {
    let text: ResolvedStyledText

    nonisolated init(text: ResolvedStyledText) {
        self.text = text
    }

    nonisolated static func makeView(
        text: Attribute<ResolvedStyledText>,
        inputs: _ViewInputs
    ) -> _ViewOutputs {
        let view = Attribute(SelectableTextRule(text: text))
        return Self.makeDebuggableView(view: .init(view), inputs: inputs)
    }

    private struct SelectableTextRule: Rule {
        @Attribute var text: ResolvedStyledText

        var value: AppKitSelectableText { .init(text: text) }
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(labelWithString: "")
        (field.cell as? NSTextFieldCell)?.wraps = true
        field.isSelectable = true
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        field.maximumNumberOfLines = text.layoutProperties.lineLimit ?? 0
        let content = text.storage ?? NSAttributedString(string: "")
        if field.attributedStringValue != content {
            field.attributedStringValue = content
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
        guard let cell = nsView.cell as? NSTextFieldCell else {
            return nil
        }
        let limit: CGFloat = 100_000
        let naturalWidth = cell.cellSize(forBounds: CGRect(x: 0, y: 0, width: limit, height: limit)).width
        let bounds = CGRect(x: 0, y: 0, width: min(proposal.width ?? naturalWidth, naturalWidth), height: limit)
        return cell.cellSize(forBounds: bounds)
    }
}
#endif
