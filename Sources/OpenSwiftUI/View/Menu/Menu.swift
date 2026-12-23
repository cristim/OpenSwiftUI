//
//  Menu.swift
//  OpenSwiftUI
//
//  Status: WIP
//
//  A button that pulls down an NSMenu of its content. The content is read the
//  way the content of a CommandMenu is, so a Picker or a Toggle is left out.

#if os(macOS)
import AppKit
@_spi(Private)
public import OpenSwiftUICore

/// A control for presenting a menu of actions.
@available(OpenSwiftUI_v2_0, *)
@available(watchOS, unavailable)
public struct Menu<Label, Content>: View where Label: View, Content: View {
    private let label: Label
    private let content: Content
    @Environment(\.collectsMenuItems) private var collectsMenuItems
    @Environment(\.isEnabled) private var isEnabled

    /// Creates a menu with a custom label.
    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    public var body: some View {
        if collectsMenuItems {
            SubmenuItem(label: label, content: content)
        } else {
            HStack(spacing: 4) {
                label
                Image(systemName: "chevron.down")
            }
            .opacity(isEnabled ? 1 : 0.5)
            .overlay {
                MenuAnchor(content: AnyView(content))
            }
        }
    }
}

@available(*, unavailable)
extension Menu: Sendable {}

// MARK: - MenuAnchor

/// Takes the clicks on the label and places the menu under it.
@available(OpenSwiftUI_v2_0, *)
private struct MenuAnchor: NSViewRepresentable {
    var content: AnyView

    func makeNSView(context: Context) -> MenuAnchorView {
        MenuAnchorView()
    }

    func updateNSView(_ view: MenuAnchorView, context: Context) {
        view.content = content
        view.environment = context.environment
    }
}

// Darling's headers import the method under another Swift name than Apple's,
// so it is called by selector.
@objc
private protocol PositionedMenu {
    @objc(popUpMenuPositioningItem:atLocation:inView:)
    func popUp(item: NSMenuItem?, at location: NSPoint, in view: NSView?) -> Bool
}

@preconcurrency
@MainActor
final class MenuAnchorView: NSView {
    var content = AnyView(EmptyView())
    var environment = EnvironmentValues()

    // The host hears of every change of the environment, updateNSView only of
    // changes to the keys it has read.
    private var currentEnvironment: EnvironmentValues {
        (superview as? any AnyPlatformViewHost)?.environment ?? environment
    }

    // The content is read only when the menu is shown.
    private(set) lazy var entriesMenu = AppKitEntriesMenu { [unowned self] reader in
        reader.setContent(content, environment: currentEnvironment)
    }

    @preconcurrency
    @MainActor
    override func mouseDown(with event: NSEvent) {
        guard currentEnvironment.isEnabled else {
            return
        }
        let menu = unsafeBitCast(entriesMenu.menu, to: PositionedMenu.self)
        _ = menu.popUp(item: nil, at: .zero, in: self)
    }
}
#endif
