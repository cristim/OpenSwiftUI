//
//  InteractiveDismissDisabledTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
import OpenAttributeGraphShims
import OpenSwiftUI
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct InteractiveDismissDisabledTests {
    @Test(arguments: [false, true])
    func popoverBehaviorFollowsItsContent(disabled: Bool) throws {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 200, height: 160)
        let host = NSHostingView(rootView: Root(disabled: disabled))
        host.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }

        #expect(behavior(in: host, waitingFor: disabled) == expectedBehavior(disabled))
        // The other value alone could be the initial one, so wait for the change too.
        host.rootView = Root(disabled: !disabled)
        #expect(behavior(in: host, waitingFor: !disabled) == expectedBehavior(!disabled))
        popover(in: host)?.close()
    }

    private struct Root: View {
        let disabled: Bool

        var body: some View {
            Color.clear
                .frame(width: 100, height: 100)
                .popover(isPresented: .constant(true)) {
                    Color.red
                        .frame(width: 40, height: 40)
                        .interactiveDismissDisabled(disabled)
                }
        }
    }

    private func expectedBehavior(_ disabled: Bool) -> NSPopover.Behavior {
        disabled ? .applicationDefined : .transient
    }

    private func behavior(in host: NSView, waitingFor disabled: Bool) -> NSPopover.Behavior? {
        let end = Date().addingTimeInterval(3)
        while popover(in: host)?.behavior != expectedBehavior(disabled) && Date() < end {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
        return popover(in: host)?.behavior
    }

    /// The popover is private to the anchor view that presents it.
    private func popover(in view: NSView) -> NSPopover? {
        if let popover = Mirror(reflecting: view).descendant("popover") as? NSPopover {
            return popover
        }
        return view.subviews.lazy.compactMap { popover(in: $0) }.first
    }
}
#endif
