//
//  RepresentableHitTestingTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private struct HitTestPlainRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private struct HitTestButtonRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSButton { NSButton(title: "Go", target: nil, action: nil) }
    func updateNSView(_ nsView: NSButton, context: Context) {}
}

private final class HitTestMouseDownView: NSView {
    override func mouseDown(with event: NSEvent) {}
}

private struct HitTestMouseDownRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> HitTestMouseDownView { HitTestMouseDownView() }
    func updateNSView(_ nsView: HitTestMouseDownView, context: Context) {}
}

/// A button covered by a label, so that the label is what AppKit hits.
private struct HitTestLabeledButtonRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: "", target: nil, action: nil)
        let label = NSTextField(labelWithString: "Go")
        label.frame = button.bounds
        label.autoresizingMask = [.width, .height]
        button.addSubview(label)
        return button
    }

    func updateNSView(_ nsView: NSButton, context: Context) {}
}

private struct HitTestImageRepresentable: NSViewRepresentable {
    var isEditable = false

    func makeNSView(context: Context) -> NSImageView {
        let view = NSImageView()
        view.isEditable = isEditable
        return view
    }

    func updateNSView(_ nsView: NSImageView, context: Context) {}
}

@MainActor
private func nextRelease(until deadline: Date, inMode mode: RunLoop.Mode) -> NSEvent? {
    #if OPENSWIFTUI_DARLING
    let mask = 1 << Int(NSEvent.EventType.leftMouseUp.rawValue)
    return NSApplication.shared.nextEvent(matchingMask: mask, until: deadline, inMode: mode, dequeue: true)
    #else
    return NSApplication.shared.nextEvent(matching: .leftMouseUp, until: deadline, inMode: mode, dequeue: true)
    #endif
}

/// Takes the release from the queue in its own loop, as a control, a menu or a modal session does.
private final class HitTestLoopView: NSView {
    var mode = RunLoop.Mode.eventTracking

    // The wait stays under the time after which a tap gives up by itself.
    @preconcurrency
    @MainActor
    override func mouseDown(with event: NSEvent) {
        _ = nextRelease(until: Date(timeIntervalSinceNow: 0.3), inMode: mode)
    }
}

private struct HitTestLoopRepresentable: NSViewRepresentable {
    let mode: RunLoop.Mode

    func makeNSView(context: Context) -> HitTestLoopView {
        let view = HitTestLoopView()
        view.mode = mode
        return view
    }

    func updateNSView(_ nsView: HitTestLoopView, context: Context) {}
}

private struct HitTestRoot<Content: View>: View {
    var content: Content

    var body: some View {
        content.frame(width: 120, height: 80, alignment: .topLeading)
    }
}

@MainActor
private func hitTestPlatformHost(in view: NSView) -> (any AnyPlatformViewHost)? {
    if let host = view as? any AnyPlatformViewHost {
        return host
    }
    return view.subviews.lazy.compactMap { hitTestPlatformHost(in: $0) }.first
}

@MainActor
private final class TapCounter {
    var count = 0
}

@MainActor
private var representableClickTime: TimeInterval = 0

/// Hosts `content` at the top left of a 120 by 80 window.
@MainActor
private func withHitTestHost<Content: View>(
    _ content: Content,
    check: (NSWindow, NSHostingView<HitTestRoot<Content>>) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: HitTestRoot(content: content))
    host.sizingOptions = []
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    try check(window, host)
}

/// Sends a click to the gesture recognizer only, so that no view starts a tracking loop.
@MainActor
private func clickRecognizer(of host: NSView, in window: NSWindow, at point: CGPoint) throws {
    let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
    let location = host.convert(point, to: nil)
    // Seconds apart, so that two clicks never count as a double click.
    representableClickTime += 2
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
        try #require(NSEvent.mouseEvent(
            with: type, location: location, modifierFlags: [],
            timestamp: representableClickTime + Double(index) / 10,
            windowNumber: window.windowNumber, context: nil, eventNumber: index + 1, clickCount: 1,
            pressure: index == 0 ? 1 : 0
        ))
    }
    Update.perform {
        recognizer.mouseDown(with: events[0])
        recognizer.mouseUp(with: events[1])
    }
}

@MainActor
private func mouseEvent(
    _ type: NSEvent.EventType, at point: CGPoint, of host: NSView, in window: NSWindow, clickCount: Int = 1
) throws -> NSEvent {
    try #require(NSEvent.mouseEvent(
        with: type, location: host.convert(point, to: nil), modifierFlags: [],
        timestamp: Double(DispatchTime.now().uptimeNanoseconds) / 1e9, windowNumber: window.windowNumber,
        context: nil, eventNumber: 0, clickCount: clickCount, pressure: 1
    ))
}

@MainActor
private func send(
    _ type: NSEvent.EventType, to host: NSView, in window: NSWindow, at point: CGPoint, clickCount: Int = 1
) throws {
    window.sendEvent(try mouseEvent(type, at: point, of: host, in: window, clickCount: clickCount))
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
}

@MainActor
private func sendClick(to host: NSView, in window: NSWindow, at point: CGPoint, clickCount: Int = 1) throws {
    try send(.leftMouseDown, to: host, in: window, at: point, clickCount: clickCount)
    try send(.leftMouseUp, to: host, in: window, at: point, clickCount: clickCount)
}

/// Clicks a view that takes the release from the queue, so it is put there first.
@MainActor
private func sendLostClick(to host: NSView, in window: NSWindow, at point: CGPoint) throws {
    NSApplication.shared.postEvent(try mouseEvent(.leftMouseUp, at: point, of: host, in: window), atStart: true)
    try send(.leftMouseDown, to: host, in: window, at: point)
    // The view under the point has taken it, or the test shows nothing.
    let left = nextRelease(until: .distantPast, inMode: .default)
    #expect(left == nil)
}

/// A card with `view` on its left half and nothing but its background on the right.
private struct HitTestCard<Content: View>: View {
    var view: Content

    var body: some View {
        HStack(spacing: 0) {
            view.frame(width: 40, height: 40)
            Color.clear.frame(width: 40, height: 40)
        }
        .background(Color.red)
    }
}

private final class ViewEvents {
    var downs = 0
    var ups = 0
    var actions = 0
}

/// Counts what it gets, and passes it on if `passesOn`.
private final class HitTestCountingView: NSView {
    var events = ViewEvents()
    var passesOn = false

    override func mouseDown(with event: NSEvent) {
        events.downs += 1
        if passesOn { super.mouseDown(with: event) }
    }

    override func mouseUp(with event: NSEvent) {
        events.ups += 1
        if passesOn { super.mouseUp(with: event) }
    }
}

private struct HitTestCountingRepresentable: NSViewRepresentable {
    let events: ViewEvents
    var passesOn = false

    func makeNSView(context: Context) -> HitTestCountingView {
        let view = HitTestCountingView()
        view.events = events
        view.passesOn = passesOn
        return view
    }

    func updateNSView(_ nsView: HitTestCountingView, context: Context) {}
}

private struct HitTestCountingButtonRepresentable: NSViewRepresentable {
    let events: ViewEvents

    final class Coordinator: NSObject {
        var events: ViewEvents?

        @MainActor @objc func press(_ sender: Any?) { events?.actions += 1 }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSButton {
        context.coordinator.events = events
        return NSButton(title: "Go", target: context.coordinator, action: #selector(Coordinator.press(_:)))
    }

    func updateNSView(_ nsView: NSButton, context: Context) {}
}

private struct HitTestDisabledButtonRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSButton { NSButton(title: "Go", target: nil, action: nil) }
    func updateNSView(_ nsView: NSButton, context: Context) { nsView.isEnabled = false }
}

private struct HitTestLabelRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> NSTextField { NSTextField(labelWithString: "Go") }
    func updateNSView(_ nsView: NSTextField, context: Context) {}
}

@MainActor
private func firstSubview<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
    view as? T ?? view.subviews.lazy.compactMap { firstSubview(type, in: $0) }.first
}

/// The number of taps a gesture on a card around `view`, or on the card's parent, gets from two clicks in the
/// middle of the view. A view with its own tracking loop takes the release from the queue.
@MainActor
private func tapsFromTwoClicks(on view: some View, onParent: Bool = false, tracks: Bool = false) throws -> Int {
    let taps = TapCounter()
    // Drawn, so that there is a responder without unified hit testing.
    let card = view.frame(width: 80, height: 40).background(Color.red)
    let content = HStack(spacing: 0) {
        if onParent {
            HStack(spacing: 0) { card }.onTapGesture { taps.count += 1 }
        } else {
            card.onTapGesture { taps.count += 1 }
        }
    }
    try withHitTestHost(content) { window, host in
        for _ in 0 ..< 2 {
            let point = CGPoint(x: 40, y: 20)
            if tracks {
                try sendLostClick(to: host, in: window, at: point)
            } else {
                try sendClick(to: host, in: window, at: point)
            }
        }
    }
    return taps.count
}

@MainActor
struct RepresentableHitTestingTests {
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func clickAfterALostReleaseFiresTheTapOnce() throws {
        try Semantics.v5.test {
            @MainActor func check(_ view: some View) throws {
                let taps = TapCounter()
                let content = HitTestCard(view: view).onTapGesture { taps.count += 1 }
                try withHitTestHost(content) { window, host in
                    for click in 1 ... 2 {
                        try sendLostClick(to: host, in: window, at: CGPoint(x: 20, y: 20))
                        #expect(taps.count == click - 1)
                        try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20))
                        #expect(taps.count == click)
                    }
                }
            }
            try check(HitTestButtonRepresentable())
            try check(HitTestLoopRepresentable(mode: .eventTracking))
            try check(HitTestLoopRepresentable(mode: .modalPanel))
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func doubleTapCountsAfreshAfterALostRelease() throws {
        try Semantics.v5.test {
            let taps = TapCounter()
            let content = HitTestCard(view: HitTestButtonRepresentable())
                .onTapGesture(count: 2) { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try sendLostClick(to: host, in: window, at: CGPoint(x: 20, y: 20))
                try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20))
                #expect(taps.count == 0)
                try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20), clickCount: 2)
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func lostReleaseInOneWindowLeavesTheOtherAlone() throws {
        try Semantics.v5.test {
            let first = TapCounter()
            let second = TapCounter()
            let content = HitTestCard(view: HitTestButtonRepresentable())
            // Both are hosted before the press, which gives up by itself after 0.75 s.
            try withHitTestHost(content.onTapGesture { first.count += 1 }) { window, host in
                try withHitTestHost(content.onTapGesture { second.count += 1 }) { other, otherHost in
                    try sendLostClick(to: host, in: window, at: CGPoint(x: 20, y: 20))
                    try sendClick(to: otherHost, in: other, at: CGPoint(x: 60, y: 20))
                    #expect(second.count == 1)
                    try sendClick(to: host, in: window, at: CGPoint(x: 60, y: 20))
                    #expect(first.count == 1)
                }
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func platformViewGetsThePressBeforeTheGestures() throws {
        for semantics in [Semantics.v5, Semantics.v6] {
            try semantics.test {
                for onParent in [false, true] {
                    let button = ViewEvents()
                    let buttonTaps = try tapsFromTwoClicks(
                        on: HitTestCountingButtonRepresentable(events: button), onParent: onParent, tracks: true
                    )
                    #expect(buttonTaps == 0)
                    #expect(button.actions == 2)

                    let keeping = ViewEvents()
                    let kept = try tapsFromTwoClicks(on: HitTestCountingRepresentable(events: keeping), onParent: onParent)
                    #expect(kept == 0)
                    #expect(keeping.downs == 2)

                    // The gesture takes the press that is passed on, and the release with it.
                    let passing = ViewEvents()
                    let passed = try tapsFromTwoClicks(
                        on: HitTestCountingRepresentable(events: passing, passesOn: true), onParent: onParent
                    )
                    #expect(passed == 2)
                    #expect(passing.downs == 2)
                    #expect(passing.ups == 0)

                    #expect(try tapsFromTwoClicks(on: HitTestPlainRepresentable(), onParent: onParent) == 2)
                    #expect(try tapsFromTwoClicks(on: HitTestLabelRepresentable(), onParent: onParent) == 2)
                }
            }
        }
    }

    // The gesture gets a press exactly when something that hit tests is above the view there.
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func onlyWhatIsAboveThePlatformViewTakesThePressFromIt() throws {
        try Semantics.v5.test {
            @MainActor func taps(_ content: (AnyView) -> some View) throws -> Int {
                try tapsFromTwoClicks(on: content(AnyView(HitTestCountingRepresentable(events: ViewEvents()))))
            }
            #expect(try taps { view in ZStack { Color.blue; view } } == 0)
            #expect(try taps { view in ZStack { view; Color.blue } } == 2)
            #expect(try taps { view in ZStack { view.zIndex(1); Color.blue } } == 0)
            #expect(try taps { view in ZStack { view; Color.blue.zIndex(-1) } } == 0)
            #expect(try taps { view in view.background(Color.blue) } == 0)
            #expect(try taps { view in view.overlay(Color.blue.frame(width: 20, height: 20)) } == 2)
            #expect(try taps { view in view.overlay(Color.blue.allowsHitTesting(false)) } == 0)
            #expect(try taps { view in view.overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray)) } == 0)
            // Beside the click.
            #expect(try taps { view in view.overlay(Color.blue.frame(width: 10, height: 10).offset(x: -30)) } == 0)
            // Both in groups of their own.
            #expect(try taps { view in ZStack { ZStack { view }.opacity(0.9); HStack { Color.blue }.opacity(0.9) } } == 2)
        }
    }

    // A tap area that draws nothing takes the press when it is above the view,
    // not when it is around, behind or beside it.
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func clearTapAreaTakesThePressOnlyFromAbove() throws {
        for semantics in [Semantics.v5, Semantics.v6] {
            try semantics.test {
                let area = TapCounter()
                let clear = Color.clear.contentShape(Rectangle()).onTapGesture { area.count += 1 }
                let field = HitTestCountingRepresentable(events: ViewEvents())
                @MainActor func check(_ view: some View, fires: Int, line: Int = #line) throws {
                    area.count = 0
                    // Taps of the card around, which none of these may fire.
                    #expect(try tapsFromTwoClicks(on: view) == 0, "line \(line)")
                    #expect(area.count == fires, "line \(line)")
                }
                try check(ZStack { field; clear }, fires: 2)
                try check(field.overlay(clear), fires: 2)
                // The view of the outer tree is the scroll view.
                try check(ZStack { ScrollView { field.frame(width: 80, height: 40) }; clear }, fires: 2)
                try check(ZStack { ZStack { field }.background(Color.blue); HStack { clear } }, fires: 2)
                try check(ZStack { clear; field }, fires: 0)
                try check(ZStack { field.zIndex(1); clear }, fires: 0)
                try check(field.background(clear), fires: 0)
                try check(field.overlay(clear.frame(width: 10, height: 10).offset(x: -30)), fires: 0)
                try check(field.overlay(clear.hidden()), fires: 0)
                try check(field.overlay(clear.allowsHitTesting(false)), fires: 0)
                // A card around the view: what is hit is its background, behind the view,
                // or its content shape, which contains the view.
                try check(field.background(Color.blue).onTapGesture { area.count += 1 }, fires: 0)
                try check(field.padding(10).contentShape(Rectangle()).onTapGesture { area.count += 1 }, fires: 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func buttonOverAPlatformViewKeepsItsClick() throws {
        for semantics in [Semantics.v5, Semantics.v6] {
            try semantics.test {
                let taps = TapCounter()
                let presses = TapCounter()
                let content = HitTestCountingRepresentable(events: ViewEvents())
                    .frame(width: 80, height: 40)
                    .overlay(
                        Button { presses.count += 1 } label: { Color.blue.frame(width: 20, height: 20) }
                            .buttonStyle(.plain)
                    )
                    .background(Color.red)
                    .onTapGesture { taps.count += 1 }
                try withHitTestHost(content) { window, host in
                    try sendClick(to: host, in: window, at: CGPoint(x: 40, y: 20))
                }
                #expect(presses.count == 1)
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func whatIsScrolledAwayDoesNotCoverAPlatformView() throws {
        try Semantics.v5.test {
            let taps = TapCounter()
            let events = ViewEvents()
            let content = VStack(spacing: 0) {
                HitTestCountingRepresentable(events: events).frame(width: 80, height: 40)
                ScrollView {
                    VStack(spacing: 0) {
                        Color.blue.frame(width: 80, height: 40)
                        Color.green.frame(width: 80, height: 200)
                    }
                }
                .frame(width: 80, height: 40)
            }
            .background(Color.red)
            .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                let scroll = try #require(firstSubview(NSScrollView.self, in: host))
                // The first row goes up, over the view above the scroll view.
                scroll.contentView.scroll(to: CGPoint(x: 0, y: 40))
                scroll.reflectScrolledClipView(scroll.contentView)
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
                try sendClick(to: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(events.downs == 1)
                #expect(taps.count == 0)
            }
        }
    }

    // A press that the gestures of a hosting view took is not given to those around it as well.
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func buttonInAScrollViewKeepsItsPressWithUnifiedHitTesting() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let presses = TapCounter()
            let content = ScrollView {
                Button { presses.count += 1 } label: { Color.red.frame(width: 120, height: 30) }
                    .buttonStyle(.plain)
            }
            .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { try sendClick(to: $1, in: $0, at: CGPoint(x: 60, y: 15)) }
            #expect(presses.count == 1)
            #expect(taps.count == 0)
        }
    }

    // A gesture on the press shows that the button's press is not the gestures' at all.
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func pressOnAButtonDoesNotStartADragAroundIt() throws {
        try Semantics.v5.test {
            let drags = TapCounter()
            let content = HitTestCountingButtonRepresentable(events: ViewEvents())
                .frame(width: 80, height: 40)
                .background(Color.red)
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in drags.count += 1 })
            try withHitTestHost(content) { try sendLostClick(to: $1, in: $0, at: CGPoint(x: 40, y: 20)) }
            #expect(drags.count == 0)
        }
    }

    // The view is in a hosting view of its own, and passes the press on from there. A high priority gesture outside
    // does not stop the one inside yet: they are in two gesture graphs.
    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [false, true])
    func passedOnPressReachesTheGesturesAroundAScrollView(highPriority: Bool) throws {
        try Semantics.v5.test {
            let inner = TapCounter()
            let outer = TapCounter()
            let scroll = ScrollView {
                HitTestCountingRepresentable(events: ViewEvents(), passesOn: true)
                    .frame(width: 80, height: 40)
                    .background(Color.red)
                    .onTapGesture { inner.count += 1 }
            }
            let tap = TapGesture().onEnded { outer.count += 1 }
            @MainActor func click(_ content: some View) throws {
                try withHitTestHost(content) { try sendClick(to: $1, in: $0, at: CGPoint(x: 60, y: 15)) }
            }
            if highPriority {
                try click(scroll.highPriorityGesture(tap))
            } else {
                try click(scroll.simultaneousGesture(tap))
            }
            #expect(outer.count == 1)
            #expect(inner.count == 1)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func disabledControlsLeaveTheTapToTheCard() throws {
        try Semantics.v5.test {
            #expect(try tapsFromTwoClicks(on: HitTestDisabledButtonRepresentable().disabled(true)) == 2)
            #expect(try tapsFromTwoClicks(on: Menu("Go") { Button("A") {} }.disabled(true)) == 2)
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func tapOnOffsetRepresentable() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestPlainRepresentable()
                .frame(width: 40, height: 20)
                .offset(x: 60, y: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 80, y: 50))
                #expect(taps.count == 1)
                // Where the view would be without the offset, and beside it.
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 112, y: 50))
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func tapOnRepresentableInContainer() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HStack(spacing: 0) {
                Color.clear.frame(width: 50, height: 20)
                HitTestPlainRepresentable()
                    .frame(width: 40, height: 20)
                    .onTapGesture { taps.count += 1 }
            }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 70, y: 10))
                #expect(taps.count == 1)
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 70, y: 60))
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func nativeButtonKeepsItsClick() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestButtonRepresentable()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                let center = CGPoint(x: 40, y: 20)
                let hit = host.hitTest(host.convert(center, to: host.superview))
                #expect(hit is NSButton)
                try clickRecognizer(of: host, in: window, at: center)
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [(false, 1), (true, 0)])
    func disabledRepresentableIgnoresTaps(disabled: Bool, expected: Int) throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestPlainRepresentable()
                .frame(width: 40, height: 20)
                .onTapGesture { taps.count += 1 }
                .disabled(disabled)
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                #expect(taps.count == expected)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc), arguments: [(false, 1), (true, 0)])
    func onlyAnEditableImageViewKeepsItsClick(isEditable: Bool, expected: Int) throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestImageRepresentable(isEditable: isEditable)
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(taps.count == expected)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func viewHandlingMouseDownKeepsItsClick() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestMouseDownRepresentable()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func labelInsideControlLeavesTheClickToTheControl() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = HitTestLabeledButtonRepresentable()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                let point = CGPoint(x: 40, y: 20)
                #expect(host.hitTest(host.convert(point, to: host.superview)) is NSTextField)
                try clickRecognizer(of: host, in: window, at: point)
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func movedRepresentableIsHitAtItsNewPlace() throws {
        try Semantics.v6.test {
            let taps = TapCounter()
            @MainActor func content(x: CGFloat) -> some View {
                HitTestPlainRepresentable()
                    .frame(width: 40, height: 20)
                    .offset(x: x)
                    .onTapGesture { taps.count += 1 }
            }
            try withHitTestHost(content(x: 0)) { window, host in
                host.rootView = HitTestRoot(content: content(x: 60))
                host.layoutSubtreeIfNeeded()
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 20, y: 10))
                #expect(taps.count == 0)
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 80, y: 10))
                #expect(taps.count == 1)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func shapeAboveControlTakesTheTap() throws {
        try Semantics.v6.test {
            let below = TapCounter()
            let above = TapCounter()
            let content = ZStack {
                HitTestButtonRepresentable()
                    .onTapGesture { below.count += 1 }
                Rectangle()
                    .onTapGesture { above.count += 1 }
            }
            .frame(width: 80, height: 40)
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(above.count == 1)
                #expect(below.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func gestureRecognizerKeepsItsClick() throws {
        struct RecognizerView: NSViewRepresentable {
            func makeNSView(context: Context) -> NSView {
                let view = NSView(frame: .zero)
                view.addGestureRecognizer(NSClickGestureRecognizer(target: nil, action: nil))
                return view
            }
            func updateNSView(_ view: NSView, context: Context) {}
        }
        try Semantics.v6.test {
            let taps = TapCounter()
            let content = RecognizerView()
                .frame(width: 80, height: 40)
                .onTapGesture { taps.count += 1 }
            try withHitTestHost(content) { window, host in
                try clickRecognizer(of: host, in: window, at: CGPoint(x: 40, y: 20))
                #expect(taps.count == 0)
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
    func responderNeedsUnifiedHitTesting() throws {
        let content = HitTestPlainRepresentable().frame(width: 40, height: 20)
        try Semantics.v5.test {
            try withHitTestHost(content) { _, host in
                let platformHost = try #require(hitTestPlatformHost(in: host))
                let missing = platformHost.responder == nil
                #expect(missing)
            }
        }
        try Semantics.v6.test {
            try withHitTestHost(content) { _, host in
                let platformHost = try #require(hitTestPlatformHost(in: host))
                let present = platformHost.responder != nil
                #expect(present)
            }
        }
    }
}
#endif
