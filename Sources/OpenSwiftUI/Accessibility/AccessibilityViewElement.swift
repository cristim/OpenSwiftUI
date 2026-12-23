//
//  AccessibilityViewElement.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
import OpenSwiftUICore

/// The hosting view, seen without its generic parameter.
// Only the member is on the main actor: on the protocol it would isolate the whole hosting view, also on Darling.
protocol AccessibilityFocusHost: NSView {
    @MainActor var accessibilityTree: AccessibilityAttachment.Tree { get }
}

/// What AppKit sees of one accessibility attachment.
final class AccessibilityViewElement: NSAccessibilityElement {
    private let press: (() -> Void)?
    private let showMenu: (() -> Void)?
    private let adjust: ((AccessibilityAdjustmentDirection) -> Void)?
    private let focusRequests: [FocusRequest]
    // Set during construction and read only by AppKit's accessibility calls, which are on the main thread.
    nonisolated(unsafe) private weak var host: (any AccessibilityFocusHost)?

    init(_ attachment: AccessibilityAttachment, host: any AccessibilityFocusHost) {
        press = attachment.actions.first { $0.name == nil }?.handler
        showMenu = attachment.showMenu
        adjust = attachment.adjust
        focusRequests = attachment.focusRequests
        self.host = host
        super.init()
    }

    func follows(_ request: FocusRequest) -> Bool {
        focusRequests.contains { $0.hasSameTarget(as: request) }
    }

    override func isAccessibilityFocused() -> Bool {
        focusRequests.contains { $0.matches() }
    }

    override func setAccessibilityFocused(_ focused: Bool) {
        if focused {
            // Another state would otherwise keep saying that its view has the focus.
            MainActor.assumeIsolated {
                for other in host?.accessibilityTree.focusRequests ?? [] where !follows(other) && other.matches() {
                    other.update(false)
                }
            }
        }
        for request in focusRequests {
            request.update(focused)
        }
    }

    /// Whether this element has what the action needs, or `nil` for any other selector.
    private func offers(_ selector: Selector) -> Bool? {
        switch NSStringFromSelector(selector) {
        case "accessibilityPerformPress": press != nil
        case "accessibilityPerformShowMenu": showMenu != nil
        case "accessibilityPerformIncrement", "accessibilityPerformDecrement": adjust != nil
        default: nil
        }
    }

    private func performAdjustment(_ direction: AccessibilityAdjustmentDirection) -> Bool {
        adjust?(direction)
        return adjust != nil
    }

    // Darling's NSAccessibilityElement does not declare these methods.
    #if OPENSWIFTUI_DARLING
    @objc func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        offers(selector) ?? responds(to: selector)
    }

    @objc func accessibilityPerformPress() -> Bool {
        press?()
        return press != nil
    }

    @objc func accessibilityPerformShowMenu() -> Bool {
        showMenu?()
        return showMenu != nil
    }

    @objc func accessibilityPerformIncrement() -> Bool { performAdjustment(.increment) }

    @objc func accessibilityPerformDecrement() -> Bool { performAdjustment(.decrement) }
    #else
    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        offers(selector) ?? super.isAccessibilitySelectorAllowed(selector)
    }

    override func accessibilityPerformPress() -> Bool {
        press?()
        return press != nil
    }

    override func accessibilityPerformShowMenu() -> Bool {
        showMenu?()
        return showMenu != nil
    }

    override func accessibilityPerformIncrement() -> Bool { performAdjustment(.increment) }

    override func accessibilityPerformDecrement() -> Bool { performAdjustment(.decrement) }
    #endif
}

/// Tests replace it, because they cannot observe a posted notification.
@MainActor var postAccessibilityFocusNotification: (AccessibilityViewElement) -> Void = {
    NSAccessibility.post(element: $0, notification: .focusedUIElementChanged)
}

/// Tells assistive technologies to move to the element that follows `request`.
func announceAccessibilityFocus(_ request: FocusRequest) {
    // The view graph is still updating here, and finding the element reads it.
    DispatchQueue.main.async {
        guard request.matches() else { return }
        for window in NSApplication.shared.windows {
            guard let content = window.contentView, let element = focusedElement(in: content, for: request) else {
                continue
            }
            postAccessibilityFocusNotification(element)
            return
        }
    }
}

@MainActor
private func focusedElement(in view: NSView, for request: FocusRequest) -> AccessibilityViewElement? {
    if let host = view as? any AccessibilityFocusHost,
       host.accessibilityTree.focusRequests.contains(where: { $0.hasSameTarget(as: request) }),
       let element = focusedElement(among: host.accessibilityChildren(), for: request) {
        return element
    }
    return view.subviews.lazy.compactMap { focusedElement(in: $0, for: request) }.first
}

private func focusedElement(among children: [Any]?, for request: FocusRequest) -> AccessibilityViewElement? {
    for case let element as AccessibilityViewElement in children ?? [] {
        if element.follows(request) { return element }
        if let child = focusedElement(among: element.accessibilityChildren(), for: request) { return child }
    }
    return nil
}

extension AccessibilityAttachment.Tree {
    var focusRequests: [FocusRequest] {
        switch self {
        case .empty: []
        case let .branch(children): children.flatMap(\.focusRequests)
        case let .attachment(attachment, child): attachment.focusRequests + child.focusRequests
        }
    }
}
#endif
