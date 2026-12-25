//
//  AppKitListTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Combine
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
    height: CGFloat = listSize.height,
    check: (NSWindow, NSView, NSScrollView) throws -> Void
) throws {
    _ = NSApplication.shared
    let size = CGSize(width: listSize.width, height: height)
    let frame = CGRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: size.width, height: size.height))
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

/// A sidebar section: a 30 pt header at y 6, then two 20 pt red rows.
@available(macOS 14.0, *)
private struct SidebarSection: View {
    @State var expanded: Bool
    var collapsible = true
    var headerHeight: CGFloat = 30

    var body: some View {
        List {
            Section(isExpanded: $expanded) {
                ForEach(0..<2, id: \.self) { _ in Color.red.frame(height: 20) }
            } header: {
                Color.clear.frame(height: 10)
            }
            .collapsible(collapsible)
        }
        .listStyle(.sidebar)
        .environment(\.defaultMinListHeaderHeight, headerHeight)
    }
}

@MainActor
private func isDrawn(_ host: NSView, x: CGFloat, y: CGFloat) throws -> Bool {
    try color(bitmap(of: host), x: x, y: y).alphaComponent > 0.9
}

/// Whether anything is drawn where the header's chevron goes.
@MainActor
private func hasChevron(_ host: NSView) throws -> Bool {
    let image = try bitmap(of: host)
    return try (108...124).contains { x in
        try (13...29).contains { y in
            try color(image, x: CGFloat(x), y: CGFloat(y)).alphaComponent > 0
        }
    }
}

@Test(.tags(.aigc))
@MainActor
@available(macOS 14.0, *)
func collapsedSidebarSectionHidesItsRows() throws {
    for expanded in [true, false] {
        try withList(SidebarSection(expanded: expanded)) { _, host, _ in
            let drawn = try isDrawn(host, x: 70, y: 48)
            #expect(drawn == expanded)
            let chevron = try hasChevron(host)
            #expect(chevron)
        }
    }
}

@Test(.tags(.aigc))
@MainActor
@available(macOS 14.0, *)
func nonCollapsibleSectionKeepsItsRowsAndHasNoChevron() throws {
    try withList(SidebarSection(expanded: false, collapsible: false)) { _, host, _ in
        let drawn = try isDrawn(host, x: 70, y: 48)
        #expect(drawn)
        let chevron = try hasChevron(host)
        #expect(!chevron)
    }
}

@Test(.tags(.aigc))
@MainActor
@available(macOS 14.0, *)
func headerHasTheMinimumHeaderHeight() throws {
    try withList(SidebarSection(expanded: true, headerHeight: 50)) { _, host, _ in
        let drawnAt48 = try isDrawn(host, x: 70, y: 48)
        #expect(!drawnAt48)
        let drawnAt68 = try isDrawn(host, x: 70, y: 68)
        #expect(drawnAt68)
    }
}

@Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
@MainActor
@available(macOS 14.0, *)
func chevronClickTogglesTheSection() throws {
    try Semantics.v6.test {
        try withList(SidebarSection(expanded: true)) { window, host, viewport in
            for expanded in [false, true] {
                try click(CGPoint(x: 116, y: 21), in: viewport, window: window)
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
                host.layoutSubtreeIfNeeded()
                let drawn = try isDrawn(host, x: 70, y: 48)
                #expect(drawn == expanded)
            }
        }
    }
}

private final class Expansion: ObservableObject {
    @Published var sections = [true, true]
    var secondSectionAppearances = 0
}

/// Two sections whose rows have the same IDs: red ones, then blue ones.
@available(macOS 14.0, *)
private struct TwoSections: View {
    @ObservedObject var model: Expansion
    let inForEach: Bool

    var body: some View {
        List {
            if inForEach {
                ForEach(0..<2, id: \.self) { section($0) }
            } else {
                section(0)
                section(1)
            }
        }
        .listStyle(.sidebar)
        .environment(\.defaultMinListHeaderHeight, 30)
    }

    private func section(_ number: Int) -> some View {
        Section(isExpanded: $model.sections[number]) {
            ForEach(0..<2, id: \.self) { _ in
                (number == 0 ? Color.red : Color.blue)
                    .frame(height: 20)
                    .onAppear {
                        if number == 1 { model.secondSectionAppearances += 1 }
                    }
            }
        } header: {
            Color.clear.frame(height: 10)
        }
    }
}

@MainActor
private func update(_ host: NSView) {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    host.layoutSubtreeIfNeeded()
}

@MainActor
private func isBlue(_ host: NSView, y: CGFloat) throws -> Bool {
    let image = try bitmap(of: host)
    let scale = CGFloat(image.pixelsWide) / listSize.width
    let pixel = try #require(image.colorAt(x: Int(70 * scale), y: Int(y * scale)))
    return pixel.alphaComponent > 0.9 && pixel.blueComponent > pixel.redComponent + 0.4
}

// The binding changes from outside the list here, without a click.
@Test(.tags(.aigc), arguments: [false, true])
@MainActor
@available(macOS 14.0, *)
func collapsingASectionKeepsTheRowsOfTheNext(inForEach: Bool) throws {
    let model = Expansion()
    try withList(TwoSections(model: model, inForEach: inForEach), height: 180) { _, host, _ in
        update(host)
        let blueAt124 = try isBlue(host, y: 124)
        #expect(blueAt124)
        #expect(model.secondSectionAppearances == 2)
        model.sections[0] = false
        update(host)
        let blueAt80 = try isBlue(host, y: 80)
        #expect(blueAt80)
        let blueAt102 = try isBlue(host, y: 102)
        #expect(blueAt102)
        let drawnAt146 = try isDrawn(host, x: 70, y: 146)
        #expect(!drawnAt146)
        #expect(model.secondSectionAppearances == 2)
        model.sections[0] = true
        update(host)
        let blueAt48 = try isBlue(host, y: 48)
        #expect(!blueAt48)
        let drawnAt48 = try isDrawn(host, x: 70, y: 48)
        #expect(drawnAt48)
        let blueAt124After = try isBlue(host, y: 124)
        #expect(blueAt124After)
    }
}

@Test(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
@MainActor
@available(macOS 14.0, *)
func disabledListIgnoresTheChevron() throws {
    try Semantics.v6.test {
        try withList(SidebarSection(expanded: true).disabled(true)) { window, host, viewport in
            try click(CGPoint(x: 116, y: 21), in: viewport, window: window)
            update(host)
            let drawn = try isDrawn(host, x: 70, y: 48)
            #expect(drawn)
        }
    }
}
#endif
