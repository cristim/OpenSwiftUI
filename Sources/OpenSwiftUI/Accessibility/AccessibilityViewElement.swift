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
    private let escape: (() -> Void)?
    private let delete: (() -> Void)?
    private let adjust: ((AccessibilityAdjustmentDirection) -> Void)?
    let focusRequests: [FocusRequest]
    init(_ attachment: AccessibilityAttachment) {
        press = attachment.actions.first { $0.name == nil }?.handler
        showMenu = attachment.showMenu
        escape = attachment.escape
        delete = attachment.delete
        adjust = attachment.adjust
        focusRequests = attachment.focusRequests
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
            nonisolated(unsafe) let requests = focusRequests
            MainActor.assumeIsolated { moveAccessibilityFocus(to: requests) }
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
        // AppKit's name for the escape action is cancel.
        case "accessibilityPerformCancel": escape != nil
        case "accessibilityPerformDelete": delete != nil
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

    @objc func accessibilityPerformCancel() -> Bool {
        escape?()
        return escape != nil
    }

    @objc func accessibilityPerformDelete() -> Bool {
        delete?()
        return delete != nil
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

    override func accessibilityPerformCancel() -> Bool {
        escape?()
        return escape != nil
    }

    override func accessibilityPerformDelete() -> Bool {
        delete?()
        return delete != nil
    }

    override func accessibilityPerformIncrement() -> Bool { performAdjustment(.increment) }

    override func accessibilityPerformDecrement() -> Bool { performAdjustment(.decrement) }
    #endif
}

/// The requests of the one view that has the accessibility focus. Hosting views, such as the
/// one of a ScrollView, share them, so one application has one such view.
@MainActor private var accessibilityFocusedRequests: [FocusRequest] = []

/// Resets the states of the view that had the focus, which would otherwise keep saying so.
@MainActor
private func moveAccessibilityFocus(to requests: [FocusRequest]) {
    for previous in accessibilityFocusedRequests where !requests.contains(where: previous.hasSameTarget(as:)) {
        previous.update(false)
    }
    accessibilityFocusedRequests = requests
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
        let element = focusedElement(for: request)
        moveAccessibilityFocus(to: element?.focusRequests.filter { $0.matches() } ?? [request])
        if let element {
            postAccessibilityFocusNotification(element)
        }
    }
}

/// Resets the state of a view that disappeared, unless another view has taken over its target.
func releaseAccessibilityFocus(_ request: FocusRequest) {
    // A replacement may only be in the tree after this update.
    DispatchQueue.main.async {
        // The update does nothing unless the state still names the view.
        if focusedElement(for: request) == nil {
            request.update(false)
        }
    }
}

@MainActor
private func focusedElement(for request: FocusRequest) -> AccessibilityViewElement? {
    NSApplication.shared.windows.lazy
        .compactMap { $0.contentView.flatMap { focusedElement(in: $0, for: request) } }
        .first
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
