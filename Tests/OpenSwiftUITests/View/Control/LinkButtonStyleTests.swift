//
//  LinkButtonStyleTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag))
struct LinkButtonStyleTests {
    @Test
    func linkStyleDrawsTheLabelInTheAccentColor() {
        let linked = colors(Button(action: {}) { Rectangle() }.buttonStyle(.link))
        #expect(!linked.isEmpty)
        #expect(linked == colors(Rectangle().foregroundColor(.accentColor)))
        #expect(linked != colors(Button(action: {}) { Rectangle() }))
    }

    @Test
    func borderedStyleInsideALinkStyleWins() {
        let inner = Button(action: {}) { Rectangle() }.buttonStyle(.bordered)
        #expect(colors(inner.buttonStyle(.link)) == colors(inner))
    }

    @Test
    func linkSurfaceHasTheLinkTrait() throws {
        let body = LinkButtonSurface(label: EmptyView(), action: {}).body
        let modifier = try #require(
            Mirror(reflecting: body).descendant("modifier") as? AccessibilityAttachmentModifier
        )
        #expect(modifier.storage.value.traits.contains(.isLink))
    }

    @Test(arguments: [false, true])
    func clickingALinkButtonRunsItsActionUnlessDisabled(disabled: Bool) throws {
        try Semantics.v6.test {
            var count = 0
            let root = Button(action: { count += 1 }) { Rectangle() }
                .buttonStyle(.link)
                .disabled(disabled)
            _ = NSApplication.shared
            let frame = CGRect(x: 0, y: 0, width: 100, height: 80)
            let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            let host = NSHostingView(rootView: root)
            host.sizingOptions = []
            host.frame = frame
            window.contentView = host
            host.updateViewGraph { $0.instantiateIfNeeded() }
            let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
            func event(_ type: NSEvent.EventType, number: Int) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(
                    with: type,
                    location: host.convert(CGPoint(x: 50, y: 40), to: nil),
                    modifierFlags: [],
                    timestamp: Double(number),
                    windowNumber: window.windowNumber,
                    context: nil,
                    eventNumber: number,
                    clickCount: 1,
                    pressure: type == .leftMouseDown ? 1 : 0
                ))
            }
            let down = try event(.leftMouseDown, number: 1)
            let up = try event(.leftMouseUp, number: 2)
            Update.perform {
                recognizer.mouseDown(with: down)
                recognizer.mouseUp(with: up)
            }
            #expect(count == (disabled ? 0 : 1))
        }
    }

    private func colors<Content: View>(_ content: Content) -> [String] {
        DisplayListUtil.renderDisplayList(content)
            .components(separatedBy: "(color ")
            .dropFirst()
            .map { String($0.prefix { $0 != ")" }) }
    }
}
#endif
