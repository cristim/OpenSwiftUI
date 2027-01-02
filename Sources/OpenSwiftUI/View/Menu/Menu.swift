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
    private let primaryAction: (() -> Void)?
    private let onPresentationChanged: ((Bool) -> Void)?
    @Environment(\.collectsMenuItems) private var collectsMenuItems
    @Environment(\.menuStyles) private var styles

    /// Creates a menu with a custom label.
    nonisolated public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
        self.primaryAction = nil
        self.onPresentationChanged = nil
    }

    /// Creates a menu with a custom label and a presentation-change callback.
    @available(OpenSwiftUI_v3_0, *)
    nonisolated public init(
        onPresentationChanged: @escaping (Bool) -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.content = content()
        self.label = label()
        self.primaryAction = nil
        self.onPresentationChanged = onPresentationChanged
    }

    /// Creates a menu with a custom label. A click on the label runs `primaryAction`; a click on the indicator or a
    /// long press shows the menu.
    @available(OpenSwiftUI_v3_0, *)
    nonisolated public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label,
        primaryAction: @escaping () -> Void
    ) {
        self.content = content()
        self.label = label()
        self.primaryAction = primaryAction
        self.onPresentationChanged = nil
    }

    public var body: some View {
        if collectsMenuItems {
            SubmenuItem(label: label, content: content)
        } else if let style = styles.last {
            styled(style)
        } else {
            MenuControl(
                label: label,
                content: AnyView(content),
                primaryAction: primaryAction,
                onPresentationChanged: onPresentationChanged
            )
        }
    }

    private func styled<S: MenuStyle>(_ style: S) -> AnyView {
        AnyView(
            ResolvedMenuStyle(
                configuration: MenuStyleConfiguration(
                    content: AnyView(content),
                    primaryAction: primaryAction,
                    onPresentationChanged: onPresentationChanged
                )
            )
            .modifier(MenuStyleModifier(style: style))
            .viewAlias(MenuStyleConfiguration.Label.self) { label }
            // A menu that the style itself makes gets the next style.
            .transformEnvironment(\.menuStyles) { _ = $0.popLast() }
        )
    }
}

// The condition is on each initializer, not on the extension: it is part of the exported name.
@available(OpenSwiftUI_v2_0, *)
extension Menu {
    /// Creates a menu whose label is a localized text.
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(content: content) { Text(titleKey) }
    }

    /// Creates a menu whose label is a text.
    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S,
        @ViewBuilder content: () -> Content
    ) where Label == Text, S: StringProtocol {
        self.init(content: content) { Text(title) }
    }
}

@available(OpenSwiftUI_v2_0, *)
extension Menu where Label == Text {
    /// Creates a menu with a primary action whose label is a localized text.
    @available(OpenSwiftUI_v3_0, *)
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content, label: { Text(titleKey) }, primaryAction: primaryAction)
    }

    /// Creates a menu with a primary action whose label is a text.
    @available(OpenSwiftUI_v3_0, *)
    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S,
        @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) where S: StringProtocol {
        self.init(content: content, label: { Text(title) }, primaryAction: primaryAction)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension Menu where Label == OpenSwiftUI.Label<Text, Image> {
    /// Creates a menu whose label is a localized text and a symbol.
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { OpenSwiftUI.Label(titleKey, systemImage: systemImage) }
    }

    /// Creates a menu whose label is a text and a symbol.
    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) where S: StringProtocol {
        self.init(content: content) { OpenSwiftUI.Label(title, systemImage: systemImage) }
    }
}

@available(OpenSwiftUI_v3_0, *)
extension Menu where Label == OpenSwiftUI.Label<Text, Image> {
    /// Creates a menu with a primary action whose label is a localized text and a symbol.
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        systemImage: String,
        @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(
            content: content,
            label: { OpenSwiftUI.Label(titleKey, systemImage: systemImage) },
            primaryAction: primaryAction
        )
    }

    /// Creates a menu with a primary action whose label is a text and a symbol.
    @_disfavoredOverload
    nonisolated public init<S>(
        _ title: S,
        systemImage: String,
        @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) where S: StringProtocol {
        self.init(
            content: content,
            label: { OpenSwiftUI.Label(title, systemImage: systemImage) },
            primaryAction: primaryAction
        )
    }
}

@available(OpenSwiftUI_v2_0, *)
extension Menu where Label == MenuStyleConfiguration.Label, Content == MenuStyleConfiguration.Content {
    /// Creates the menu that a style was asked to draw.
    nonisolated public init(_ configuration: MenuStyleConfiguration) {
        self.content = configuration.content
        self.label = configuration.label
        self.primaryAction = configuration.primaryAction
        self.onPresentationChanged = configuration.onPresentationChanged
    }
}

@available(*, unavailable)
extension Menu: Sendable {}

// MARK: - MenuControl

/// The menu as a button, drawn by the current button style. The anchor takes the clicks, so the style never sees
/// the button pressed.
@available(OpenSwiftUI_v2_0, *)
struct MenuControl<Label: View>: View {
    var label: Label
    var content: AnyView
    var primaryAction: (() -> Void)?
    var onPresentationChanged: ((Bool) -> Void)? = nil
    @Environment(\.showsMenuIndicator) private var showsIndicator
    @Environment(\.buttonStyles) private var buttonStyles
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: {}) {
            HStack(spacing: 4) {
                label
                if showsIndicator {
                    Image(systemName: "chevron.down")
                }
            }
        }
        // A button style dims a disabled button itself.
        .opacity(isEnabled || !buttonStyles.isEmpty ? 1 : 0.5)
        .overlay {
            MenuAnchor(
                content: content,
                primaryAction: primaryAction,
                onPresentationChanged: onPresentationChanged,
                showsIndicator: showsIndicator
            )
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
extension MenuControl where Label == MenuStyleConfiguration.Label {
    init(_ configuration: MenuStyleConfiguration) {
        self.init(
            label: configuration.label,
            content: configuration.content.content,
            primaryAction: configuration.primaryAction,
            onPresentationChanged: configuration.onPresentationChanged
        )
    }
}

// MARK: - MenuAnchor

/// Takes the clicks on the label and places the menu under it.
@available(OpenSwiftUI_v2_0, *)
private struct MenuAnchor: NSViewRepresentable, NonDrawingPlatformView {
    var content: AnyView
    var primaryAction: (() -> Void)?
    var onPresentationChanged: ((Bool) -> Void)?
    var showsIndicator: Bool

    func makeNSView(context: Context) -> MenuAnchorView {
        MenuAnchorView()
    }

    func updateNSView(_ view: MenuAnchorView, context: Context) {
        view.content = content
        view.primaryAction = primaryAction
        view.onPresentationChanged = onPresentationChanged
        view.showsIndicator = showsIndicator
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

extension NSWindow {
    /// The next drag or release of the left mouse button.
    fileprivate func nextPressEvent(until deadline: Date) -> NSEvent? {
        #if OPENSWIFTUI_DARLING
        let mask = 1 << Int(NSEvent.EventType.leftMouseUp.rawValue) | 1 << Int(NSEvent.EventType.leftMouseDragged.rawValue)
        return nextEvent(matchingMask: mask, until: deadline, inMode: .eventTracking, dequeue: true)
        #else
        return nextEvent(
            matching: [.leftMouseUp, .leftMouseDragged], until: deadline, inMode: .eventTracking, dequeue: true
        )
        #endif
    }
}

@preconcurrency
@MainActor
final class MenuAnchorView: NSView {
    var content = AnyView(EmptyView())
    var primaryAction: (() -> Void)?
    var onPresentationChanged: ((Bool) -> Void)?
    var showsIndicator = true
    var environment = EnvironmentValues()
    var popUpMenu: @MainActor (NSMenu, NSView) -> Bool = { menu, view in
        let positioned = unsafeBitCast(menu, to: PositionedMenu.self)
        return positioned.popUp(item: nil, at: .zero, in: view)
    }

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
            super.mouseDown(with: event)
            return
        }
        // The loops of this method and of the menu take the release from the gestures, which saw the press.
        // The action can remove this view from the window.
        let window = window
        defer {
            if let view = window?.contentView {
                AppKitGestureRecognizer.forgetPress(in: AppKitGestureRecognizer.recognizers(under: view))
            }
        }
        if let primaryAction, !isOnIndicator(convert(event.locationInWindow, from: nil)) {
            // Without an event in this time it is a long press, which shows the menu.
            let deadline = Date(timeIntervalSinceNow: 0.5)
            while let next = window?.nextPressEvent(until: deadline) {
                guard next.type == .leftMouseUp else {
                    continue
                }
                if bounds.contains(convert(next.locationInWindow, from: nil)) {
                    primaryAction()
                }
                return
            }
        }
        let onPresentationChanged = self.onPresentationChanged
        onPresentationChanged?(true)
        defer { onPresentationChanged?(false) }
        _ = popUpMenu(entriesMenu.menu, self)
    }

    /// Whether a point is at the end of the label, where the indicator is.
    func isOnIndicator(_ point: NSPoint) -> Bool {
        guard showsIndicator else {
            return false
        }
        let width: CGFloat = 20
        return currentEnvironment.layoutDirection == .rightToLeft
            ? point.x < bounds.minX + width
            : point.x > bounds.maxX - width
    }
}
#endif
