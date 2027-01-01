//
//  ContextMenuItems.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore

// MARK: - PresentedContextMenu

/// The context menu that a view shows. NSMenu does not retain the targets of its items or its delegate.
@preconcurrency
@MainActor
final class PresentedContextMenu {
    private var shown: AppKitEntriesMenu?

    nonisolated init() {}

    /// A menu of the items of `content` as they are now, or nil if there are none.
    func menu(content: AnyView, environment: EnvironmentValues) -> NSMenu? {
        // AppKit asks again before it shows the menu.
        let menu = AppKitEntriesMenu { reader in
            reader.setContent(content, environment: environment)
        }
        menu.menuNeedsUpdate(menu.menu)
        guard !menu.menu.items.isEmpty else {
            return nil
        }
        shown?.detach()
        shown = menu
        return menu.menu
    }
}

// MARK: - The menu under the pointer

extension PresentedContextMenu {
    /// The menu of the innermost view with one around what is hit at the event's location.
    func menu(for event: NSEvent, in host: any HitTestingLeafPlatformView) -> NSMenu? {
        var point = event.locationInWindow
        if _SemanticFeature_v3.isEnabled {
            point.y = (host.window?.frame.height ?? 0) - point.y
        }
        let responders = Update.perform {
            let hit = host.responderForHitTesting?.hitTest(globalPoint: point, radius: 1)
            return hit?.sequence.compactMap { $0 as? ContextMenuResponder } ?? []
        }
        // Apple documents that a closure that returns nothing deactivates the menu. That the click then goes to
        // the views around, as it does for a disabled view here, is our guess.
        for responder in responders where responder.environment.isEnabled {
            if let menu = menu(content: responder.menuItems, environment: responder.environment) {
                return menu
            }
        }
        return nil
    }
}

// MARK: - ContextMenuItemsModifier

/// Leads from what a click hits to the menu of the views around it.
private final class ContextMenuResponder: DefaultLayoutViewResponder {
    var menuItems = AnyView(EmptyView())
    var environment = EnvironmentValues()
}

struct ContextMenuItemsModifier: MultiViewModifier, PrimitiveViewModifier {
    var menuItems: AnyView

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        guard inputs.preferences.requiresViewResponders else {
            return outputs
        }
        outputs.preferences.viewResponders = Attribute(ContextMenuResponderFilter(
            modifier: modifier.value,
            environment: inputs.environment,
            children: .init(outputs.preferences.viewResponders),
            responder: ContextMenuResponder(inputs: inputs)
        ))
        return outputs
    }
}

private struct ContextMenuResponderFilter: StatefulRule {
    @Attribute var modifier: ContextMenuItemsModifier
    @Attribute var environment: EnvironmentValues
    @OptionalAttribute var children: [ViewResponder]?
    let responder: ContextMenuResponder

    typealias Value = [ViewResponder]

    func updateValue() {
        responder.menuItems = modifier.menuItems
        responder.environment = environment
        if let (children, changed) = $children?.changedValue(), changed {
            responder.children = children
        }
        if !hasValue {
            value = [responder]
        }
    }
}
#endif
