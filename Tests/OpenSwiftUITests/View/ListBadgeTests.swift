// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Foundation
import OpenAttributeGraphShims
@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

private final class Model {
    var setCount: ((Int) -> Void)?
    var appearances = 0
}

@available(macOS 12.0, *)
private struct Rows: View {
    let model: Model
    @State private var count = 3

    var body: some View {
        List {
            Color.red
                .frame(height: 20)
                .onAppear { model.appearances += 1 }
                .badge(count)
            Color.blue.frame(height: 20).badge(0)
            Color.gray.frame(height: 20)
            Divider().accessibilityIdentifier("divider")
        }
        .listStyle(.plain)
        .onAppear { model.setCount = { count = $0 } }
    }
}

@MainActor
private func elements(in view: NSView) -> [NSAccessibilityElement] {
    func walk(_ element: Any) -> [NSAccessibilityElement] {
        guard let element = element as? NSAccessibilityElement else { return [] }
        return [element] + (element.accessibilityChildren() ?? []).flatMap(walk)
    }
    return (view.accessibilityChildren() ?? []).flatMap(walk) + view.subviews.flatMap { elements(in: $0) }
}

@MainActor
private func labels(in view: NSView) -> [String] {
    elements(in: view).compactMap { $0.accessibilityLabel() }.filter { !$0.isEmpty }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct ListBadgeTests {
    @Test
    func rowsShowNonZeroBadgesAndKeepTheirState() {
        guard #available(macOS 12.0, *) else { return }
        _ = NSApplication.shared
        let model = Model()
        let frame = CGRect(x: 0, y: 0, width: 200, height: 160)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Rows(model: model))
        host.frame = frame
        window.contentView = host

        func settle(until expected: Set<String>) {
            let end = Date().addingTimeInterval(3)
            repeat {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date().addingTimeInterval(0.02))
            } while Set(labels(in: host)) != expected && Date() < end
            #expect(Set(labels(in: host)) == expected)
        }

        settle(until: ["3"])
        let right = window.convertToScreen(host.convert(host.bounds, to: nil)).maxX
        let badge = elements(in: host).first { $0.accessibilityLabel() == "3" }
        let edge = badge?.accessibilityFrame().maxX ?? 0
        #expect(edge > right - 24 && edge <= right + 1)
        // A vertical divider would be narrow and tall.
        let divider = elements(in: host).first { $0.accessibilityIdentifier() == "divider" }
        let size = divider?.accessibilityFrame().size ?? .zero
        #expect(size.height > 0 && size.height <= 2 && size.width > 100)
        model.setCount?(0)
        settle(until: [])
        model.setCount?(12)
        settle(until: ["12"])
        #expect(model.appearances == 1)
    }
}
#endif
