//
//  AppKitListTests.swift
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

private let listSize = CGSize(width: 140, height: 110)

@MainActor
private func listViewport(inside parent: NSView) -> NSScrollView? {
    if let viewport = parent as? NSScrollView {
        return viewport
    }
    return parent.subviews.lazy.compactMap { listViewport(inside: $0) }.first
}

@MainActor
private func withList<Content: View>(
    _ content: Content,
    check: (NSWindow, NSView, NSScrollView) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(origin: .zero, size: listSize)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: listSize.width, height: listSize.height))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    let viewport = try #require(listViewport(inside: host))
    viewport.layoutSubtreeIfNeeded()
    try check(window, host, viewport)
}

@MainActor
private var clickTime: TimeInterval = 0

/// Clicks a point given in the coordinates of the list's document.
@MainActor
private func click(
    _ point: CGPoint, in viewport: NSScrollView, window: NSWindow, modifiers: NSEvent.ModifierFlags = []
) throws {
    let document = try #require(viewport.contentView.subviews.first)
    let hosted = try #require(document.subviews.first)
    let recognizer = try #require(hosted.gestureRecognizers.first as? AppKitGestureRecognizer)
    let location = document.convert(point, to: nil)
    // Seconds apart, so that two clicks never count as a double click.
    clickTime += 2
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
        try #require(NSEvent.mouseEvent(
            with: type, location: location, modifierFlags: modifiers, timestamp: clickTime + Double(index) / 10,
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
private final class Selected {
    var value: Int?
}

@Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
@MainActor
func hostedClickSelectsOneValue() throws {
    try Semantics.v6.test {
        let selected = Selected()
        let binding = Binding<Int?>(get: { selected.value }, set: { selected.value = $0 })
        let list = List(selection: binding) {
            ForEach(0..<3, id: \.self) { _ in Color.clear.frame(height: 30) }
        }
        try withList(list) { window, _, viewport in
            try click(CGPoint(x: 70, y: 45), in: viewport, window: window)
            #expect(selected.value == 1)
            try click(CGPoint(x: 70, y: 75), in: viewport, window: window)
            #expect(selected.value == 2)
            try click(CGPoint(x: 70, y: 75), in: viewport, window: window, modifiers: .command)
            #expect(selected.value == nil)
        }
    }
}

@Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
@MainActor
@available(macOS 13.0, *)
func hostedClickReplacesARequiredSelection() throws {
    try Semantics.v6.test {
        let selected = Selected()
        selected.value = 0
        let binding = Binding<Int>(get: { selected.value ?? -1 }, set: { selected.value = $0 })
        let list = List(selection: binding) {
            ForEach(0..<3, id: \.self) { _ in Color.clear.frame(height: 30) }
        }
        try withList(list) { window, _, viewport in
            try click(CGPoint(x: 70, y: 75), in: viewport, window: window)
            #expect(selected.value == 2)
            try click(CGPoint(x: 70, y: 45), in: viewport, window: window, modifiers: .command)
            #expect(selected.value == 1)
            try click(CGPoint(x: 70, y: 45), in: viewport, window: window, modifiers: .command)
            #expect(selected.value == 1)
        }
    }
}

@MainActor
private func bitmap(of view: NSView) throws -> NSBitmapImageRep {
    let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
    view.cacheDisplay(in: view.bounds, to: image)
    return image
}

/// The color at a point of the list, measured from its top left corner.
@MainActor
private func color(_ image: NSBitmapImageRep, x: CGFloat, y: CGFloat) throws -> NSColor {
    let scale = CGFloat(image.pixelsWide) / listSize.width
    return try #require(image.colorAt(x: Int(x * scale), y: Int(y * scale)))
}

@Test(.tags(.aigc))
@MainActor
func listWithoutSelectionRendersItsRows() throws {
    let list = List {
        ForEach(0..<3, id: \.self) { _ in Color.red.frame(height: 30) }
    }
    try withList(list) { _, host, _ in
        let image = try bitmap(of: host)
        for y in [15.0, 45.0, 75.0] {
            let pixel = try color(image, x: 70, y: y)
            #expect(pixel.alphaComponent > 0.9 && pixel.redComponent > pixel.blueComponent + 0.4)
        }
        let alphaAt105 = try color(image, x: 70, y: 105).alphaComponent
        #expect(alphaAt105 == 0)
    }
}

@MainActor
private func threeRows() -> some View {
    ForEach(0..<3, id: \.self) { _ in Color.clear.frame(height: 30) }
}

@Test(.tags(.aigc))
@MainActor
func boundValueHighlightsItsRow() throws {
    let list = List(selection: Binding<Int?>.constant(1)) { threeRows() }
    try withList(list) { _, host, _ in
        let image = try bitmap(of: host)
        let alphaAt45 = try color(image, x: 70, y: 45).alphaComponent
        #expect(alphaAt45 > 0.9)
        let alphaAt15 = try color(image, x: 70, y: 15).alphaComponent
        #expect(alphaAt15 == 0)
    }
}

private struct SelectableList: View {
    @State private var selection: Int? = 1

    var body: some View {
        List(selection: $selection) { threeRows() }
    }
}

@Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
@MainActor
func hostedClickMovesTheHighlight() throws {
    try Semantics.v6.test {
        try withList(SelectableList()) { window, host, viewport in
            try click(CGPoint(x: 70, y: 75), in: viewport, window: window)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
            host.layoutSubtreeIfNeeded()
            let image = try bitmap(of: host)
            let alphaAt75 = try color(image, x: 70, y: 75).alphaComponent
            #expect(alphaAt75 > 0.9)
            let alphaAt45 = try color(image, x: 70, y: 45).alphaComponent
            #expect(alphaAt45 == 0)
        }
    }
}

@Test(.tags(.aigc))
@MainActor
@available(macOS 12.0, *)
func borderedListDrawsABorderAndPlainDoesNot() throws {
    let plain = List { threeRows() }.listStyle(.plain)
    try withList(plain) { _, host, viewport in
        #expect(viewport.convert(viewport.bounds, to: host).size == listSize)
        let alphaAt105 = try color(bitmap(of: host), x: 0, y: 105).alphaComponent
        #expect(alphaAt105 == 0)
    }
    let bordered = List { threeRows() }.listStyle(.bordered)
    try withList(bordered) { _, host, viewport in
        #expect(viewport.convert(viewport.bounds, to: host).size == CGSize(width: 138, height: 108))
        let alphaAt105 = try color(bitmap(of: host), x: 0, y: 105).alphaComponent
        #expect(alphaAt105 > 0)
    }
}

@Test(.tags(.aigc))
@MainActor
@available(macOS 12.0, *)
func alternatingBorderedRowsDiffer() throws {
    for alternates in [true, false] {
        let list = List { threeRows() }
            .listStyle(.bordered(alternatesRowBackgrounds: alternates))
        try withList(list) { _, host, _ in
            let image = try bitmap(of: host)
            let rows = try [16.0, 46.0, 76.0].map { try color(image, x: 70, y: $0) }
            #expect((rows[0] != rows[1]) == alternates)
            #expect(rows[0] == rows[2])
        }
    }
}
#endif
