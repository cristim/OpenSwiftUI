// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
private final class Recorder {
    var log: [String] = []
    let label = NSView()
}

private struct LabelView: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}

private struct RecordingStyle: ButtonStyle {
    let recorder: Recorder
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        MainActor.assumeIsolated {
            recorder.log.append("\(configuration.isPressed ? "down" : "up") \(isEnabled ? "enabled" : "disabled")")
        }
        return configuration.label.padding(10)
    }
}

/// Runs the action twice for each press.
private struct TwiceStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onTapGesture {
            configuration.trigger()
            configuration.trigger()
        }
    }
}

/// Puts a margin around the button of the next style.
private struct MarginStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(configuration).padding(20)
    }
}

@MainActor
@Suite(.serialized)
struct ButtonStyleTests {
    private let recorder = Recorder()

    private func button(_ action: @escaping () -> Void = {}) -> some View {
        Button(action: action) { LabelView(view: recorder.label).frame(width: 40, height: 20) }
    }

    /// Shows `content` in a window of 200 by 100 points; `check` gets a function that sends a mouse event.
    private func show(
        _ content: some View,
        check: (NSView, (NSEvent.EventType, CGPoint) throws -> Void) throws -> Void
    ) throws {
        // SwiftUI gestures reach an AppKit view only with the hit testing of apps built for macOS 15 or later.
        try Semantics.v6.test {
            _ = NSApplication.shared
            let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
            let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let host = NSHostingView(rootView: content)
            host.sizingOptions = []
            host.frame = frame
            window.contentView = host
            defer { window.close() }
            settle(host)
            var time = 1.0
            try check(host) { type, point in
                // The label's hosting view is another one than `host` when it is in a scroll view.
                let target = sequence(first: recorder.label as NSView) { $0.superview }
                    .flatMap(\.gestureRecognizers).compactMap { $0 as? AppKitGestureRecognizer }.first
                let recognizer = try #require(target)
                time += 0.1
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: host.convert(point, to: nil), modifierFlags: [], timestamp: time,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1,
                    pressure: type == .leftMouseUp ? 0 : 1
                ))
                Update.perform {
                    switch type {
                    case .leftMouseDown: recognizer.mouseDown(with: event)
                    case .leftMouseDragged: recognizer.mouseDragged(with: event)
                    default: recognizer.mouseUp(with: event)
                    }
                }
                settle(host)
            }
        }
    }

    private func settle(_ host: NSView) {
        for _ in 0 ..< 3 {
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        }
    }

    private let center = CGPoint(x: 100, y: 50)

    @Test
    func aCustomStyleDrawsTheButtonAndSeesThePress() throws {
        var count = 0
        try show(button { count += 1 }.buttonStyle(RecordingStyle(recorder: recorder))) { _, send in
            #expect(recorder.label.window != nil)
            #expect(recorder.log.last == "up enabled")
            try send(.leftMouseDown, center)
            #expect(recorder.log.last == "down enabled")
            #expect(count == 0)
            // Ten points outside the label, but inside the padding of the style.
            try send(.leftMouseUp, CGPoint(x: 73, y: 50))
            #expect(recorder.log.last == "up enabled")
            #expect(count == 1)
        }
    }

    @Test
    func leavingTheButtonCancelsThePress() throws {
        var count = 0
        try show(button { count += 1 }.buttonStyle(RecordingStyle(recorder: recorder))) { _, send in
            try send(.leftMouseDown, center)
            try send(.leftMouseDragged, CGPoint(x: 5, y: 5))
            #expect(recorder.log.last == "up enabled")
            try send(.leftMouseUp, CGPoint(x: 5, y: 5))
            #expect(count == 0)
        }
    }

    @Test
    func aDisabledButtonDoesNothing() throws {
        var count = 0
        let content = button { count += 1 }.buttonStyle(RecordingStyle(recorder: recorder)).disabled(true)
        try show(content) { _, send in
            #expect(recorder.log.last == "up disabled")
            try send(.leftMouseDown, center)
            try send(.leftMouseUp, center)
            #expect(!recorder.log.contains { $0.hasPrefix("down") })
            #expect(count == 0)
        }
    }

    @Test
    func aPrimitiveStyleTriggersTheActionItself() throws {
        var count = 0
        try show(button { count += 1 }.buttonStyle(TwiceStyle())) { _, send in
            try send(.leftMouseDown, center)
            try send(.leftMouseUp, center)
            #expect(count == 2)
        }
    }

    @Test
    func aButtonMadeByAStyleGetsTheNextStyle() throws {
        var count = 0
        let content = button { count += 1 }
            .buttonStyle(MarginStyle())
            .buttonStyle(RecordingStyle(recorder: recorder))
        try show(content) { _, send in
            #expect(recorder.log.last == "up enabled")
            try send(.leftMouseDown, center)
            try send(.leftMouseUp, center)
            #expect(count == 1)
        }
    }

    @Test
    func theInnermostStyleWins() throws {
        let outer = Recorder()
        let content = button()
            .buttonStyle(RecordingStyle(recorder: recorder))
            .buttonStyle(RecordingStyle(recorder: outer))
        try show(content) { _, _ in
            #expect(!recorder.log.isEmpty)
            #expect(outer.log.isEmpty)
        }
    }

    @Test
    func theAutomaticStyleIsThatOfAButtonWithoutAStyle() throws {
        var count = 0
        let content = button { count += 1 }
            .buttonStyle(.automatic)
            .buttonStyle(RecordingStyle(recorder: recorder))
        try show(content) { _, send in
            #expect(recorder.label.window != nil)
            #expect(recorder.log.isEmpty)
            try send(.leftMouseDown, center)
            try send(.leftMouseUp, center)
            #expect(count == 1)
        }
    }

    @Test
    func aStyleReachesTheContentOfAScrollView() throws {
        let content = ScrollView { button() }.buttonStyle(RecordingStyle(recorder: recorder))
        try show(content) { _, _ in
            #expect(recorder.label.window != nil)
            #expect(!recorder.log.isEmpty)
        }
    }

    @Test
    func plainAndBorderlessButtonsShowTheirLabelAndWork() throws {
        var count = 0
        try show(button { count += 1 }.buttonStyle(.plain)) { _, send in
            #expect(recorder.label.window != nil)
            try send(.leftMouseDown, center)
            try send(.leftMouseUp, center)
            #expect(count == 1)
        }
        try show(button { count += 1 }.buttonStyle(.borderless)) { _, send in
            #expect(recorder.label.window != nil)
            try send(.leftMouseDown, center)
            try send(.leftMouseUp, center)
            #expect(count == 2)
        }
    }

    @Test
    func theBorderedStylesStillDrawAndWork() throws {
        var count = 0
        for content in [
            AnyView(button { count += 1 }.buttonStyle(.bordered)),
            AnyView(button { count += 1 }.buttonStyle(.borderedProminent)),
        ] {
            let before = count
            try show(content) { _, send in
                #expect(recorder.label.window != nil)
                try send(.leftMouseDown, center)
                try send(.leftMouseUp, center)
                #expect(count == before + 1)
            }
        }
    }

    @Test
    func aDisabledButtonWithoutAStyleDoesNothing() throws {
        var count = 0
        for isDisabled in [true, false] {
            try show(button { count += 1 }.disabled(isDisabled)) { _, send in
                try send(.leftMouseDown, center)
                try send(.leftMouseUp, center)
                #expect(count == (isDisabled ? 0 : 1))
            }
        }
    }

    @Test
    func thePartsOfOtherControlsDoNotGetTheStyle() throws {
        let label = LabelView(view: recorder.label).frame(width: 40, height: 20)
        let picker = Picker("Size", selection: .constant(1)) { label.tag(1) }.pickerStyle(.radioGroup)
        try show(picker.buttonStyle(RecordingStyle(recorder: recorder))) { _, _ in
            #expect(recorder.label.window != nil)
            #expect(recorder.log.isEmpty)
        }
        let closed = DisclosureGroup(isExpanded: .constant(false)) { button() } label: { Text("More") }
        try show(closed.buttonStyle(RecordingStyle(recorder: recorder))) { _, _ in
            #expect(recorder.log.isEmpty)
        }
        let group = DisclosureGroup(isExpanded: .constant(true)) { button() } label: { Text("More") }
        try show(group.buttonStyle(RecordingStyle(recorder: recorder))) { _, _ in
            // Only the button in the content.
            #expect(recorder.log == Array(repeating: "up enabled", count: recorder.log.count))
            #expect(!recorder.log.isEmpty)
        }
    }
}
#endif
