//
//  AppKitContextMenuTests.swift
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

private let size = CGSize(width: 200, height: 150)

private func views<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
    ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { views(type, in: $0) }
}

@MainActor
private func withHost<Content: View>(
    _ content: Content, check: (NSWindow, NSView) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content.frame(width: size.width, height: size.height))
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    views(NSScrollView.self, in: host).forEach { $0.layoutSubtreeIfNeeded() }
    try check(window, host)
}

/// The menu a right click at a point of the scroll view's document gives.
@MainActor
private func menu(at point: CGPoint, of viewport: NSScrollView) throws -> NSMenu? {
    let document = try #require(viewport.contentView.subviews.first)
    let event = try #require(NSEvent.mouseEvent(
        with: .rightMouseDown, location: document.convert(point, to: nil), modifierFlags: [],
        timestamp: 0, windowNumber: viewport.window?.windowNumber ?? 0, context: nil,
        eventNumber: 1, clickCount: 1, pressure: 1
    ))
    return viewport.menu(for: event)
}

/// A plain or modified left click at a point of the scroll view's document.
@MainActor
private func click(
    _ point: CGPoint, of viewport: NSScrollView, at time: TimeInterval, modifiers: NSEvent.ModifierFlags = []
) throws {
    let document = try #require(viewport.contentView.subviews.first)
    let hosted = try #require(document.subviews.first)
    let recognizer = try #require(hosted.gestureRecognizers.first as? AppKitGestureRecognizer)
    let events = try [NSEvent.EventType.leftMouseDown, .leftMouseUp].enumerated().map { index, type in
        try #require(NSEvent.mouseEvent(
            with: type, location: document.convert(point, to: nil), modifierFlags: modifiers,
            timestamp: time + Double(index) / 100, windowNumber: viewport.window?.windowNumber ?? 0,
            context: nil, eventNumber: index + 1, clickCount: 1, pressure: index == 0 ? 1 : 0
        ))
    }
    Update.perform {
        recognizer.mouseDown(with: events[0])
        recognizer.mouseUp(with: events[1])
    }
}

/// The list's scroll view: a Table has a horizontal one around it.
@MainActor
private func listViewport(in host: NSView) throws -> NSScrollView {
    try #require(views(NSScrollView.self, in: host).last)
}

private func title(_ ids: Set<Int>) -> String {
    ids.isEmpty ? "new" : ids.sorted().map(String.init).joined(separator: ",")
}

@MainActor
private func rows() -> some View {
    ForEach(0 ..< 3, id: \.self) { _ in Color.clear.frame(height: 30) }
}

@MainActor
@Suite(.serialized)
struct AppKitContextMenuTests {
    @Test
    func theMenuNamesTheClickedRowsAndRunsItsItem() throws {
        guard #available(macOS 13.0, *) else { return }
        var performed: [Set<Int>] = []
        let list = List(selection: Binding<Set<Int>>.constant([0, 1])) { rows() }
            .contextMenu(forSelectionType: Int.self) { ids in
                Button(title(ids)) { performed.append(ids) }
            }
        try withHost(list) { _, host in
            let viewport = try listViewport(in: host)
            #expect(try menu(at: CGPoint(x: 100, y: 15), of: viewport)?.items.map(\.title) == ["0,1"])
            #expect(try menu(at: CGPoint(x: 100, y: 75), of: viewport)?.items.map(\.title) == ["2"])
            #expect(try menu(at: CGPoint(x: 100, y: 120), of: viewport)?.items.map(\.title) == ["new"])
            let shown = try #require(try menu(at: CGPoint(x: 100, y: 75), of: viewport))
            shown.performActionForItem(at: 0)
            #expect(performed == [[2]])
        }
    }

    @Test
    func thereIsNoMenuWithoutAMatchingSelectionOrItems() throws {
        guard #available(macOS 13.0, *) else { return }
        let otherType = List(selection: Binding<Set<Int>>.constant([])) { rows() }
            .contextMenu(forSelectionType: String.self) { _ in Button("No") {} }
        let empty = List(selection: Binding<Set<Int>>.constant([])) { rows() }
            .contextMenu(forSelectionType: Int.self) { _ in EmptyView() }
        let unselectable = List { rows() }
            .contextMenu(forSelectionType: Never.self) { _ in Button("No") {} }
        let disabled = List(selection: Binding<Set<Int>>.constant([])) { rows() }
            .contextMenu(forSelectionType: Int.self) { _ in Button("No") {} }
            .disabled(true)
        for list in [AnyView(otherType), AnyView(empty), AnyView(unselectable), AnyView(disabled)] {
            try withHost(list) { _, host in
                #expect(try menu(at: CGPoint(x: 100, y: 15), of: listViewport(in: host)) == nil)
            }
        }
    }

    @Test
    func rowsAreMarkedOnlyUnderTheModifier() throws {
        guard #available(macOS 13.0, *) else { return }
        let plain = List(selection: Binding<Set<Int>>.constant([])) { rows() }
        try withHost(plain) { _, host in
            #expect(views(ListRowMarkerView.self, in: host).isEmpty)
        }
        let marked = plain.contextMenu(forSelectionType: Int.self) { _ in EmptyView() }
        try withHost(marked) { _, host in
            #expect(views(ListRowMarkerView.self, in: host).count == 3)
        }
    }

    @Test
    func aScrollViewInARowGivesTheRowsMenu() throws {
        guard #available(macOS 13.0, *) else { return }
        let list = List(selection: Binding<Set<Int>>.constant([])) {
            ForEach(0 ..< 2, id: \.self) { _ in
                ScrollView { Color.clear.frame(height: 40) }.frame(height: 30)
            }
        }
        .contextMenu(forSelectionType: Int.self) { ids in Button(title(ids)) {} }
        try withHost(list) { _, host in
            let viewports = views(NSScrollView.self, in: host)
            try #require(viewports.count == 3)
            #expect(try menu(at: CGPoint(x: 100, y: 15), of: viewports[1]) == nil)
            #expect(try menu(at: CGPoint(x: 100, y: 45), of: viewports[0])?.items.map(\.title) == ["1"])
        }
    }

    @Test
    func aTableRowGivesItsID() throws {
        guard #available(macOS 13.0, *) else { return }
        struct Item: Identifiable {
            let id: Int
        }
        let table = Table([Item(id: 11), Item(id: 12)], selection: Binding<Set<Int>>.constant([])) {
            TableColumn("ID") { (item: Item) in Color.clear.frame(height: 30) }
        }
        .contextMenu(forSelectionType: Int.self) { ids in Button(title(ids)) {} }
        try withHost(table) { _, host in
            let viewport = try listViewport(in: host)
            #expect(try menu(at: CGPoint(x: 20, y: 45), of: viewport)?.items.map(\.title) == ["12"])
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func aDoubleClickRunsThePrimaryActionOnce() throws {
        guard #available(macOS 13.0, *) else { return }
        try Semantics.v6.test {
            var selected: Set<Int> = []
            var runs: [Set<Int>] = []
            let list = List(selection: Binding(get: { selected }, set: { selected = $0 })) { rows() }
                .contextMenu(forSelectionType: Int.self) { _ in EmptyView() } primaryAction: { runs.append($0) }
            try withHost(list) { _, host in
                let viewport = try listViewport(in: host)
                let first = CGPoint(x: 100, y: 15)
                let second = CGPoint(x: 100, y: 45)
                let interval = NSEvent.doubleClickInterval
                try click(first, of: viewport, at: 10)
                try click(first, of: viewport, at: 10 + interval * 2)
                #expect(runs.isEmpty)
                try click(first, of: viewport, at: 20)
                try click(second, of: viewport, at: 20 + interval / 4)
                #expect(runs.isEmpty)
                for count in 0 ..< 3 {
                    try click(second, of: viewport, at: 30 + Double(count) * interval / 4)
                }
                #expect(runs == [[1]])
                try click(first, of: viewport, at: 40)
                try click(first, of: viewport, at: 40 + interval / 4, modifiers: .command)
                #expect(runs == [[1]])
            }
        }
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func aDoubleClickOnATableRowGivesItsID() throws {
        guard #available(macOS 13.0, *) else { return }
        struct Item: Identifiable {
            let id: Int
        }
        try Semantics.v6.test {
            var selected: Int?
            var runs: [Set<Int>] = []
            let binding = Binding(get: { selected }, set: { selected = $0 })
            let table = Table([Item(id: 11), Item(id: 12)], selection: binding) {
                TableColumn("ID") { (item: Item) in Color.clear.frame(height: 30) }
            }
            .contextMenu(forSelectionType: Int.self) { _ in EmptyView() } primaryAction: { runs.append($0) }
            try withHost(table) { _, host in
                let viewport = try listViewport(in: host)
                try click(CGPoint(x: 20, y: 45), of: viewport, at: 50)
                try click(CGPoint(x: 20, y: 45), of: viewport, at: 50.1)
                #expect(runs == [[12]])
            }
        }
    }
}
#endif
