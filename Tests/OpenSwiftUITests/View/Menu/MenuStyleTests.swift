// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

private struct LabelView: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}

/// Puts a marker beside the menu of the next style.
private struct MarkedStyle: MenuStyle {
    let marker: NSView

    func makeBody(configuration: Configuration) -> some View {
        HStack {
            LabelView(view: marker).frame(width: 10, height: 10)
            Menu(configuration)
        }
    }
}

private struct FrameStyle: ButtonStyle {
    let marker: NSView

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(LabelView(view: marker))
    }
}

@MainActor
@Suite(.serialized)
struct MenuStyleTests {
    private let label = NSView()

    private var menu: some View {
        Menu {
            Button("Copy") {}
            Button("Paste") {}
        } label: {
            LabelView(view: label).frame(width: 60, height: 20)
        }
    }

    /// Shows `content` in a window and hands over the view that takes the clicks on the menu.
    private func show(_ content: some View, check: (MenuAnchorView) throws -> Void) throws {
        // SwiftUI gestures reach an AppKit view only with the hit testing of apps built for macOS 15 or later.
        try Semantics.v6.test {
            _ = NSApplication.shared
            let frame = CGRect(x: 0, y: 0, width: 300, height: 100)
            let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let host = NSHostingView(rootView: content)
            host.sizingOptions = []
            host.frame = frame
            window.contentView = host
            defer { window.close() }
            for _ in 0 ..< 3 {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
            }
            try check(#require(anchor(in: host)))
        }
    }

    private func anchor(in view: NSView) -> MenuAnchorView? {
        (view as? MenuAnchorView) ?? view.subviews.lazy.compactMap(anchor(in:)).first
    }

    private func titles(_ anchor: MenuAnchorView) -> [String] {
        anchor.entriesMenu.menuNeedsUpdate(anchor.entriesMenu.menu)
        return anchor.entriesMenu.menu.items.map(\.title)
    }

    @Test
    func aMenuWithoutAStyleShowsItsLabelAndContent() throws {
        try show(menu) { anchor in
            #expect(label.window != nil)
            #expect(titles(anchor) == ["Copy", "Paste"])
        }
    }

    @Test
    func aStyleDrawsTheMenuAndKeepsItsContent() throws {
        let marker = NSView()
        try show(menu.menuStyle(MarkedStyle(marker: marker))) { anchor in
            #expect(marker.window != nil)
            #expect(label.window != nil)
            #expect(titles(anchor) == ["Copy", "Paste"])
        }
    }

    @Test
    func aMenuMadeByAStyleGetsTheNextStyle() throws {
        let inner = NSView()
        let outer = NSView()
        let content = menu.menuStyle(MarkedStyle(marker: inner)).menuStyle(MarkedStyle(marker: outer))
        try show(content) { anchor in
            #expect(inner.window != nil)
            #expect(outer.window != nil)
            #expect(titles(anchor) == ["Copy", "Paste"])
        }
    }

    @Test
    func theButtonStyleDrawsTheMenuUnlessItIsBorderless() throws {
        let marker = NSView()
        try show(menu.menuStyle(.button).buttonStyle(FrameStyle(marker: marker))) { _ in
            #expect(marker.window != nil)
        }
        let unused = NSView()
        try show(menu.menuStyle(.borderlessButton).buttonStyle(FrameStyle(marker: unused))) { anchor in
            #expect(unused.window == nil)
            #expect(label.window != nil)
            #expect(titles(anchor) == ["Copy", "Paste"])
        }
    }

    @Test
    func aHiddenIndicatorTakesNoSpace() throws {
        var shown = CGFloat.zero
        try show(menu) { shown = $0.frame.width }
        try show(menu.menuIndicator(.hidden)) { anchor in
            #expect(anchor.frame.width == 60)
            #expect(shown > 60)
            #expect(!anchor.isOnIndicator(NSPoint(x: 59, y: 10)))
        }
    }

    @Test
    func theIndicatorIsAtTheTrailingEnd() throws {
        try show(menu) { anchor in
            #expect(anchor.isOnIndicator(NSPoint(x: anchor.bounds.maxX - 5, y: 10)))
            #expect(!anchor.isOnIndicator(NSPoint(x: 5, y: 10)))
        }
        try show(menu.environment(\.layoutDirection, .rightToLeft)) { anchor in
            #expect(anchor.isOnIndicator(NSPoint(x: 5, y: 10)))
            #expect(!anchor.isOnIndicator(NSPoint(x: anchor.bounds.maxX - 5, y: 10)))
        }
    }

    @Test
    func aClickOnTheLabelRunsThePrimaryAction() throws {
        var count = 0
        var taps = 0
        let content = Menu {
            Button("Copy") {}
        } label: {
            LabelView(view: label).frame(width: 60, height: 20)
        } primaryAction: {
            count += 1
        }
        .onTapGesture { taps += 1 }
        try show(content.menuStyle(MarkedStyle(marker: NSView()))) { anchor in
            func event(_ type: NSEvent.EventType, x: CGFloat) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(
                    with: type, location: anchor.convert(NSPoint(x: x, y: 10), to: nil), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: anchor.window?.windowNumber ?? 0, context: nil, eventNumber: 1, clickCount: 1,
                    pressure: type == .leftMouseUp ? 0 : 1
                ))
            }
            let recognizer = try #require(
                sequence(first: anchor as NSView) { $0.superview }
                    .flatMap(AppKitGestureRecognizer.recognizers(of:)).first as? AppKitGestureRecognizer
            )
            // A press and release that the menu does not take is a tap.
            Update.perform { recognizer.mouseDown(with: try! event(.leftMouseDown, x: 10)) }
            Update.perform { recognizer.mouseUp(with: try! event(.leftMouseUp, x: 10)) }
            #expect(taps == 1)
            recognizer.reset()

            NSApplication.shared.postEvent(try event(.leftMouseUp, x: 10), atStart: true)
            Update.perform { recognizer.mouseDown(with: try! event(.leftMouseDown, x: 10)) }
            anchor.mouseDown(with: try event(.leftMouseDown, x: 10))
            #expect(count == 1)
            // The gesture around the menu forgot the press.
            Update.perform { recognizer.mouseUp(with: try! event(.leftMouseUp, x: 10)) }
            #expect(taps == 1)

            // Released outside, it does nothing.
            NSApplication.shared.postEvent(try event(.leftMouseUp, x: -50), atStart: true)
            anchor.mouseDown(with: try event(.leftMouseDown, x: 10))
            #expect(count == 1)
        }
    }

    @Test
    func titlesMakeTheLabel() {
        let reader = MenuReader()
        let name = "Verbatim"
        reader.setContent(AnyView(Group {
            Menu("Edit") { Button("Copy") {} }
            Menu(name) { Button("Copy") {} }
            Menu("Symbol", systemImage: "star") { Button("Copy") {} }
        }))
        let titles = reader.entries().map { entry -> String in
            if case let .submenu(title, _, _) = entry { title } else { "" }
        }
        #expect(titles == ["Edit", "Verbatim", "Symbol"])
    }

    @Test
    func theOrderReachesTheEnvironment() {
        var environment = EnvironmentValues()
        #expect(environment.menuOrder == .automatic)
        environment.menuOrder = .fixed
        #expect(environment.menuOrder == .fixed)
        #expect(environment.menuIndicatorVisibility == .automatic)
    }
}
#endif
