// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
private final class ProbeView: NSView {
    var id = 0
}

private struct Probe: NSViewRepresentable {
    let id: Int

    func makeNSView(context: Context) -> ProbeView {
        ProbeView(frame: .zero)
    }

    func updateNSView(_ view: ProbeView, context: Context) {
        view.id = id
    }
}

private struct Item: Identifiable {
    let id: Int
}

@MainActor
private final class Selection {
    var value = 1

    var binding: Binding<Int> {
        Binding(get: { self.value }, set: { self.value = $0 })
    }
}

@MainActor
private struct Fixture<Content: View> {
    let window: NSWindow
    let host: NSHostingView<Content>

    init(_ content: Content) {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = frame
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        settle()
    }

    func settle() {
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        host.layoutSubtreeIfNeeded()
    }

    /// The probes' frames from the top left corner.
    var frames: [Int: CGRect] {
        var frames: [Int: CGRect] = [:]
        func visit(_ view: NSView) {
            if let probe = view as? ProbeView {
                let rect = probe.convert(probe.bounds, to: host)
                let y = host.isFlipped ? rect.minY : host.bounds.height - rect.maxY
                frames[probe.id] = CGRect(x: rect.minX, y: y, width: rect.width, height: rect.height)
            }
            view.subviews.forEach(visit)
        }
        visit(host)
        return frames
    }

    /// The number of every probe, with repeats, from the smallest.
    var ids: [Int] {
        func ids(_ view: NSView) -> [Int] {
            ((view as? ProbeView).map { [$0.id] } ?? []) + view.subviews.flatMap(ids)
        }
        return ids(host).sorted()
    }

    func click(_ point: CGPoint) throws {
        host.updateViewGraph { $0.instantiateIfNeeded() }
        let recognizer = try #require(host.gestureRecognizers.first as? AppKitGestureRecognizer)
        let y = host.isFlipped ? point.y : host.bounds.height - point.y
        let location = host.convert(CGPoint(x: point.x, y: y), to: nil)
        let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
            try #require(NSEvent.mouseEvent(
                with: type,
                location: location,
                modifierFlags: [],
                timestamp: 1 + Double(index) / 10,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: index + 1,
                clickCount: 1,
                pressure: index == 0 ? 1 : 0
            ))
        }
        Update.perform {
            recognizer.mouseDown(with: events[0])
            recognizer.mouseUp(with: events[1])
        }
        settle()
    }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct AppKitPickerContentTests {
    private func option(_ id: Int) -> some View {
        Probe(id: id).frame(width: 60, height: 20)
    }

    private func picker(_ selection: Binding<Int>) -> some View {
        Picker(selection: selection) {
            PickerOption(value: 1) { option(1) }
            ForEach([Item(id: 2)]) { item in
                PickerOption(value: item.id) { option(item.id) }
            }
            ForEach([3], id: \.self) { value in
                PickerOption(value: value) { option(value) }
            }
            Section {
                PickerOption(value: 4) { option(4) }
                PickerOption(value: 5) { option(5) }
            }
        } label: {
            EmptyView()
        } footer: {
            // An identifier alone would make this an option.
            ForEach([9], id: \.self) { option($0) }
        }
    }

    @Test
    func optionsAreShownInOrderWithTheFooterAfterThem() throws {
        let fixture = Fixture(picker(.constant(1)).pickerStyle(.inline))
        defer { fixture.window.close() }
        let frames = fixture.frames
        let rows = try [1, 2, 3, 4, 5, 9].map { try #require(frames[$0]) }
        #expect(zip(rows, rows.dropFirst()).allSatisfy { $0.maxY <= $1.minY })
    }

    @Test(arguments: [2, 5])
    func theMenuShowsTheSelectedOption(selection: Int) {
        let fixture = Fixture(picker(.constant(selection)).pickerStyle(.menu))
        defer { fixture.window.close() }
        #expect(Array(fixture.frames.keys) == [selection])
    }

    @Test
    func theFooterIsNotAnOption() {
        let fixture = Fixture(picker(.constant(1)).pickerStyle(.radioGroup))
        defer { fixture.window.close() }
        // As an option it would be shown twice.
        #expect(fixture.ids == [1, 2, 3, 4, 5, 9])
    }

    @Test
    func theOpenMenuShowsTheOptionsAndTheFooter() throws {
        try Semantics.v6.test {
            let fixture = Fixture(picker(.constant(1)).pickerStyle(.menu))
            defer { fixture.window.close() }
            let shown = try #require(fixture.frames[1])
            // The arrow right of the selected option, clear of the probe's own view.
            try fixture.click(CGPoint(x: shown.maxX + 14, y: shown.midY))
            // The selected option is shown in the button and in the menu.
            #expect(fixture.ids == [1, 1, 2, 3, 4, 5, 9])
        }
    }

    @Test(arguments: [2, 3, 5])
    func choosingAnotherOptionInARadioGroupWritesTheSelection(value: Int) throws {
        try Semantics.v6.test {
            let selection = Selection()
            let fixture = Fixture(picker(selection.binding).pickerStyle(.radioGroup))
            defer { fixture.window.close() }
            let row = try #require(fixture.frames[value])
            // The radio button left of the option, clear of the probe's own view.
            try fixture.click(CGPoint(x: row.minX - 13, y: row.midY))
            #expect(selection.value == value)
        }
    }

    @Test
    func choosingAnotherSegmentWritesTheSelection() throws {
        try Semantics.v6.test {
            let selection = Selection()
            let fixture = Fixture(picker(selection.binding).pickerStyle(.segmented))
            defer { fixture.window.close() }
            let segment = try #require(fixture.frames[3])
            // The segment's padding, clear of the probe's own view.
            try fixture.click(CGPoint(x: segment.midX, y: segment.minY - 2))
            #expect(selection.value == 3)
        }
    }

    private func titledPicker() -> some View {
        Picker("Choice", selection: .constant(1)) {
            PickerOption(value: 1) { option(1) }
            ForEach([Item(id: 2)]) { item in
                PickerOption(value: item.id) { option(item.id) }
            }
        }
    }

    @Test
    func aTitledPickerListsItsBuiltOptions() {
        for fixture in [
            Fixture(AnyView(titledPicker().pickerStyle(.inline))),
            Fixture(AnyView(titledPicker().pickerStyle(.radioGroup))),
            Fixture(AnyView(titledPicker().pickerStyle(.segmented))),
        ] {
            defer { fixture.window.close() }
            #expect(fixture.ids == [1, 2])
        }
    }

    @Test
    func aTitledPickerShowsTheSelectedOptionInItsButton() {
        for fixture in [
            Fixture(AnyView(titledPicker().pickerStyle(.menu))),
            Fixture(AnyView(titledPicker().pickerStyle(.wheel))),
        ] {
            defer { fixture.window.close() }
            #expect(fixture.ids == [1])
        }
    }

    @Test
    func aPickerOfTaggedViewsStillShowsItsOptions() {
        let fixture = Fixture(
            Picker("Choice", selection: .constant(1)) {
                option(1).tag(1)
                option(2).tag(2)
            }
            .pickerStyle(.inline)
        )
        defer { fixture.window.close() }
        #expect(fixture.frames.keys.sorted() == [1, 2])
    }
}
#endif
