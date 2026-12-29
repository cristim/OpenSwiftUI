// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@_spi(Private)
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
        try host(content) { try check(#require(anchor(in: $0))) }
    }

    /// Shows `content` in a window and hands over its hosting view.
    private func host(_ content: some View, check: (NSView) throws -> Void) throws {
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
            try check(host)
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
        let marker = NSView()
        let content = Menu {
            Button("Copy") {}
        } label: {
            LabelView(view: label).frame(width: 60, height: 20)
        } primaryAction: {
            count += 1
        }
        .onTapGesture { taps += 1 }
        try show(content.menuStyle(MarkedStyle(marker: marker))) { anchor in
            func event(_ type: NSEvent.EventType, in view: NSView, x: CGFloat) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(
                    with: type, location: view.convert(NSPoint(x: x, y: 5), to: nil), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: view.window?.windowNumber ?? 0, context: nil, eventNumber: 1, clickCount: 1,
                    pressure: type == .leftMouseUp ? 0 : 1
                ))
            }
            let recognizer = try #require(
                sequence(first: anchor as NSView) { $0.superview }
                    .flatMap(AppKitGestureRecognizer.recognizers(of:)).first as? AppKitGestureRecognizer
            )
            // Under v6 hit testing, MenuAnchorView owns clicks on the label so the tap gesture does not see them.
            try Update.perform { recognizer.mouseDown(with: try event(.leftMouseDown, in: anchor, x: 10)) }
            try Update.perform { recognizer.mouseUp(with: try event(.leftMouseUp, in: anchor, x: 10)) }
            #expect(taps == 0)
            recognizer.reset()

            // A press and release on the style's plain NSView marker reaches the tap gesture.
            try Update.perform { recognizer.mouseDown(with: try event(.leftMouseDown, in: marker, x: 5)) }
            try Update.perform { recognizer.mouseUp(with: try event(.leftMouseUp, in: marker, x: 5)) }
            #expect(taps == 1)
            recognizer.reset()

            defer {
                #if OPENSWIFTUI_DARLING
                let mask = 1 << Int(NSEvent.EventType.leftMouseUp.rawValue)
                _ = NSApplication.shared.nextEvent(
                    matchingMask: mask, until: .distantPast, inMode: .eventTracking, dequeue: true
                )
                #else
                _ = NSApplication.shared.nextEvent(
                    matching: .leftMouseUp, until: .distantPast, inMode: .eventTracking, dequeue: true
                )
                #endif
            }
            NSApplication.shared.postEvent(try event(.leftMouseUp, in: anchor, x: 10), atStart: true)
            try Update.perform { recognizer.mouseDown(with: try event(.leftMouseDown, in: marker, x: 5)) }
            anchor.mouseDown(with: try event(.leftMouseDown, in: anchor, x: 10))
            #expect(count == 1)
            // The gesture around the menu forgot the press.
            try Update.perform { recognizer.mouseUp(with: try event(.leftMouseUp, in: marker, x: 5)) }
            #expect(taps == 1)

            // Released outside, it does nothing.
            NSApplication.shared.postEvent(try event(.leftMouseUp, in: anchor, x: -50), atStart: true)
            anchor.mouseDown(with: try event(.leftMouseDown, in: anchor, x: 10))
            #expect(count == 1)
        }
    }

    @Test
    func aMenuButtonShowsItsLabelAndContent() throws {
        var copies = 0
        let button = MenuButton(label: LabelView(view: label).frame(width: 60, height: 20)) {
            Button("Copy") { copies += 1 }
            Button("Paste") {}.disabled(true)
        }
        try show(button) { anchor in
            #expect(label.window != nil)
            #expect(titles(anchor) == ["Copy", "Paste"])
            let menu = anchor.entriesMenu.menu
            #expect(menu.items.map(\.isEnabled) == [true, false])
            #expect(copies == 0)
            menu.performActionForItem(at: 0)
            #expect(copies == 1)
        }
    }

    @Test
    func aMenuButtonInAMenuIsASubmenu() {
        let reader = MenuReader()
        let name = "Verbatim"
        reader.setContent(AnyView(Group {
            MenuButton("Edit") { Button("Copy") {} }
            MenuButton(name) { Button("Copy") {} }.disabled(true)
        }))
        let submenus = reader.entries().map { entry -> String in
            if case let .submenu(title, isEnabled, entries) = entry { "\(title) \(isEnabled) \(entries.count)" } else { "" }
        }
        #expect(submenus == ["Edit true 1", "Verbatim false 1"])
    }

    @Test
    func theBorderlessPickerStyleIsNotDrawnByTheButtonStyle() throws {
        let picker = Picker(selection: .constant(1)) {
            Text("One").tag(1)
        } label: {
            LabelView(view: label).frame(width: 60, height: 20)
        }
        let bordered = NSView()
        try host(picker.pickerStyle(.menu).buttonStyle(FrameStyle(marker: bordered))) { _ in
            #expect(label.window != nil)
            #expect(bordered.window != nil)
        }
        let borderless = NSView()
        try host(picker.pickerStyle(BorderlessMenuPickerStyle()).buttonStyle(FrameStyle(marker: borderless))) { _ in
            #expect(label.window != nil)
            #expect(borderless.window == nil)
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
