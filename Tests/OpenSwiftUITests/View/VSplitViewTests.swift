// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

private struct Pane: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}

@MainActor
private struct Fixture {
    let window: NSWindow
    let host: NSHostingView<AnyView>
    let axis: Axis

    init(axis: Axis = .vertical, _ content: some View) {
        _ = NSApplication.shared
        self.axis = axis
        let frame = CGRect(origin: .zero, size: CGSize(307, in: axis, by: 200))
        window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: AnyView(content))
        host.sizingOptions = []
        window.contentView = host
        host.layoutSubtreeIfNeeded()
    }

    func frame(_ view: NSView) -> CGRect { view.convert(view.bounds, to: host) }

    /// Lets the run loop render the last change, as it does between the events of a real drag.
    func settle() {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        host.layoutSubtreeIfNeeded()
    }

    /// An interrupted drag is reset without a mouse up, so it never ends.
    func drag(from start: CGFloat, by distance: CGFloat, interrupted: Bool = false) throws {
        host.updateViewGraph { $0.instantiateIfNeeded() }
        let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
        func event(_ type: NSEvent.EventType, _ position: CGFloat, _ number: Int) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type, location: host.convert(CGPoint(position, in: axis, by: 100), to: nil), modifierFlags: [],
                timestamp: 1 + Double(number) / 10, windowNumber: window.windowNumber, context: nil,
                eventNumber: number, clickCount: 1, pressure: 1
            ))
        }
        let down = try event(.leftMouseDown, start, 1)
        let halfway = try event(.leftMouseDragged, start + distance / 2, 2)
        let moved = try event(.leftMouseDragged, start + distance, 3)
        let up = try event(.leftMouseUp, start + distance, 4)
        Update.perform { recognizer.mouseDown(with: down) }
        for event in [halfway, moved] {
            Update.perform { recognizer.mouseDragged(with: event) }
            settle()
        }
        Update.perform {
            if interrupted {
                recognizer.reset()
            } else {
                recognizer.mouseUp(with: up)
            }
        }
        settle()
    }
}

@MainActor
@Suite(.serialized)
struct VSplitViewTests {
    @Test
    func panesShareTheHeightAndADragMovesIt() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView { Pane(view: top); Pane(view: bottom) })
        defer { fixture.window.close() }
        #expect(fixture.frame(top) == CGRect(x: 0, y: 0, width: 200, height: 150))
        #expect(fixture.frame(bottom) == CGRect(x: 0, y: 157, width: 200, height: 150))
        try fixture.drag(from: 153, by: 40)
        #expect(fixture.frame(top) == CGRect(x: 0, y: 0, width: 200, height: 190))
        #expect(fixture.frame(bottom) == CGRect(x: 0, y: 197, width: 200, height: 110))
    }

    @Test
    func anHSplitViewSharesTheWidth() throws {
        let leading = NSView(), trailing = NSView()
        let fixture = Fixture(axis: .horizontal, HSplitView { Pane(view: leading); Pane(view: trailing) })
        defer { fixture.window.close() }
        #expect(fixture.frame(leading) == CGRect(x: 0, y: 0, width: 150, height: 200))
        #expect(fixture.frame(trailing) == CGRect(x: 157, y: 0, width: 150, height: 200))
        try fixture.drag(from: 153, by: 40)
        #expect(fixture.frame(leading) == CGRect(x: 0, y: 0, width: 190, height: 200))
        #expect(fixture.frame(trailing) == CGRect(x: 197, y: 0, width: 110, height: 200))
    }

    @Test
    func anHSplitViewMirrorsADragForARightToLeftLayout() throws {
        let leading = NSView(), trailing = NSView()
        let fixture = Fixture(
            axis: .horizontal,
            HSplitView { Pane(view: leading); Pane(view: trailing) }.environment(\.layoutDirection, .rightToLeft)
        )
        defer { fixture.window.close() }
        try fixture.drag(from: 153, by: 40)
        #expect(fixture.frame(leading).width == 110)
        #expect(fixture.frame(trailing).width == 190)
    }

    @Test
    func aDragStopsAtTheMinimumHeight() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView {
            Pane(view: top)
            Pane(view: bottom).frame(minHeight: 100)
        })
        defer { fixture.window.close() }
        try fixture.drag(from: 153, by: 120)
        #expect(fixture.frame(top).height == 200)
        #expect(fixture.frame(bottom).height == 100)
    }

    @Test
    func aDragAfterAnInterruptedOneStartsFromTheCurrentHeights() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView { Pane(view: top); Pane(view: bottom) })
        defer { fixture.window.close() }
        try fixture.drag(from: 153, by: 40, interrupted: true)
        #expect(fixture.frame(top).height == 190)
        // Not the point where the first drag stopped, so that heights from a drag that goes on give another result.
        try fixture.drag(from: 195, by: 10)
        #expect(fixture.frame(top).height == 200)
        #expect(fixture.frame(bottom).height == 100)
    }

    @Test
    func aDividerStillMovesAfterAPaneIsRemoved() throws {
        let top = NSView(), middle = NSView(), bottom = NSView()
        func split(showsMiddle: Bool) -> some View {
            VSplitView {
                Pane(view: top)
                if showsMiddle {
                    Pane(view: middle)
                }
                Pane(view: bottom)
            }
        }
        let fixture = Fixture(split(showsMiddle: true))
        defer { fixture.window.close() }
        try fixture.drag(from: fixture.frame(top).maxY + 3, by: 20, interrupted: true)
        fixture.host.rootView = AnyView(split(showsMiddle: false))
        fixture.settle()
        let height = fixture.frame(top).height
        try fixture.drag(from: fixture.frame(top).maxY + 3, by: 10)
        #expect(abs(fixture.frame(top).height - height - 10) < 1)
    }

    @Test
    func draggedProportionsSurviveAResize() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView { Pane(view: top); Pane(view: bottom) })
        defer { fixture.window.close() }
        try fixture.drag(from: 153, by: 40)
        fixture.window.setContentSize(CGSize(width: 200, height: 607))
        fixture.settle()
        #expect(fixture.frame(top).height == 380)
        #expect(fixture.frame(bottom).height == 220)
    }

    @Test
    func aClickOnADividerKeepsNoWeights() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView {
            Pane(view: top)
            Pane(view: bottom).frame(minHeight: 200)
        })
        defer { fixture.window.close() }
        try fixture.drag(from: 103, by: 0)
        fixture.window.setContentSize(CGSize(width: 200, height: 607))
        fixture.settle()
        #expect(fixture.frame(top).height == 300)
        #expect(fixture.frame(bottom).height == 300)
    }

    @Test
    func limitsOfOnePaneGoToTheOthers() {
        let free = SplitPane(minimum: 0, maximum: .infinity)
        let small = SplitPane(minimum: 0, maximum: 20)
        let large = SplitPane(minimum: 80, maximum: .infinity)
        #expect([free, small, free].sharing(120, weights: [1, 1, 1]) == [50, 20, 50])
        #expect([free, large, free].sharing(120, weights: [1, 1, 1]) == [20, 80, 20])
        #expect([free, free].sharing(120, weights: [3, 1]) == [90, 30])
        #expect([large, large].sharing(120, weights: [1, 1]) == [80, 80])
        #expect([small, small].sharing(120, weights: [1, 1]) == [20, 20])
        #expect([free, free].sharing(120, weights: [0, 0]) == [60, 60])
    }

    @Test
    func movingADividerKeepsTheOtherPanes() {
        let panes = [
            SplitPane(minimum: 10, maximum: 60, length: 40),
            SplitPane(minimum: 30, maximum: .infinity, length: 50),
            SplitPane(minimum: 0, maximum: .infinity, length: 70),
        ]
        #expect(panes.movingDivider(after: 0, by: 5) == [45, 45, 70])
        #expect(panes.movingDivider(after: 0, by: 100) == [60, 30, 70])
        #expect(panes.movingDivider(after: 0, by: -100) == [10, 80, 70])
        #expect(panes.movingDivider(after: 1, by: -100) == [40, 30, 90])
        let impossible = [
            SplitPane(minimum: 60, maximum: 100, length: 40),
            SplitPane(minimum: 60, maximum: 100, length: 40),
        ]
        #expect(impossible.movingDivider(after: 0, by: 10) == [40, 40])
    }

    @Test
    func aDragAtTheSameLocationAfterAnInterruptedOneStartsFresh() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView { Pane(view: top); Pane(view: bottom) })
        defer { fixture.window.close() }
        // Drag 1 from y=153: 150/150 -> 190/110, interrupted without mouseUp.
        try fixture.drag(from: 153, by: 40, interrupted: true)
        #expect(fixture.frame(top).height == 190)
        // Resize to 247 (240 for panes): 190:110 scales to exact 152/88, so divider spans 152...159.
        fixture.window.setContentSize(CGSize(width: 200, height: 247))
        fixture.settle()
        #expect(fixture.frame(top).height == 152)
        #expect(fixture.frame(bottom).height == 88)
        // Drag 2 at the exact same startLocation (y=153) must use fresh 152/88, not stale 150/150.
        try fixture.drag(from: 153, by: 20)
        #expect(fixture.frame(top).height == 172)
        #expect(fixture.frame(bottom).height == 68)
    }

    @Test
    func aDragBackToStartRestoresStartingHeights() throws {
        let top = NSView(), bottom = NSView()
        let fixture = Fixture(VSplitView { Pane(view: top); Pane(view: bottom) })
        defer { fixture.window.close() }
        fixture.host.updateViewGraph { $0.instantiateIfNeeded() }
        let recognizer = try #require(fixture.host.gestureRecognizers.first as? AppKitGestureRecognizer)
        func event(_ type: NSEvent.EventType, _ y: CGFloat, _ number: Int) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type, location: fixture.host.convert(CGPoint(x: 100, y: y), to: nil), modifierFlags: [],
                timestamp: 1 + Double(number) / 10, windowNumber: fixture.window.windowNumber, context: nil,
                eventNumber: number, clickCount: 1, pressure: 1
            ))
        }
        let down = try event(.leftMouseDown, 153, 1)
        let moved = try event(.leftMouseDragged, 193, 2)
        let back = try event(.leftMouseDragged, 153, 3)
        let up = try event(.leftMouseUp, 153, 4)
        Update.perform { recognizer.mouseDown(with: down) }
        Update.perform { recognizer.mouseDragged(with: moved) }
        fixture.settle()
        #expect(fixture.frame(top).height == 190)
        Update.perform { recognizer.mouseDragged(with: back) }
        fixture.settle()
        Update.perform { recognizer.mouseUp(with: up) }
        fixture.settle()
        #expect(fixture.frame(top).height == 150)
        #expect(fixture.frame(bottom).height == 150)
    }

    @Test
    func duplicatePaneIDsKeepAllDividers() {
        let first = NSView(), second = NSView(), third = NSView()
        let fixture = Fixture(VSplitView {
            Pane(view: first).id("same")
            Pane(view: second).id("same")
            Pane(view: third).id("same")
        })
        defer { fixture.window.close() }
        #expect(abs(fixture.frame(first).height - 97.67) < 1)
        #expect(abs(fixture.frame(second).height - 97.67) < 1)
        #expect(abs(fixture.frame(third).height - 97.67) < 1)
        #expect(fixture.frame(second).minY - fixture.frame(first).maxY == 7)
        #expect(fixture.frame(third).minY - fixture.frame(second).maxY == 7)
    }
}
#endif
