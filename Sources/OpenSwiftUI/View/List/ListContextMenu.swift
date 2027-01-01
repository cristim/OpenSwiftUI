//
//  ListContextMenu.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
import OpenSwiftUICore

// MARK: - ListContextMenu

/// The rows of one list that a click can name, and the menu being shown.
@preconcurrency
@MainActor
final class ListContextMenu {
    private struct WeakRow {
        weak var view: ListRowMarkerView?
    }

    private var rows: [WeakRow] = []
    private let presented = PresentedContextMenu()

    nonisolated init() {}

    func add(_ view: ListRowMarkerView) {
        rows.removeAll { $0.view == nil }
        rows.append(WeakRow(view: view))
    }

    private func value(at location: NSPoint, in window: NSWindow?) -> AnyHashable? {
        rows.lazy.compactMap(\.view).first {
            $0.window === window && $0.bounds.contains($0.convert(location, from: nil))
        }?.value
    }

    /// The menu for a click in `viewport`, or nil if there is nothing to show.
    func menu<Value: Hashable>(
        for event: NSEvent,
        in viewport: NSView,
        selection: ListSelection<Value>,
        content: (Set<Value>) -> AnyView,
        environment: EnvironmentValues
    ) -> NSMenu? {
        let clicked = value(at: event.locationInWindow, in: viewport.window)?.base as? Value
        let view = content(contextMenuItems(clicked: clicked, selection: selection))
        // The clicked set stays for as long as the menu does.
        return presented.menu(content: view, environment: environment)
    }
}

// MARK: - ListRowMarker

/// Marks the area of a row, without taking its clicks.
final class ListRowMarkerView: NSView {
    var value = AnyHashable(0)

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@available(OpenSwiftUI_v1_0, *)
struct ListRowMarker: NSViewRepresentable, NonDrawingPlatformView {
    let value: AnyHashable
    let menu: ListContextMenu

    func makeNSView(context: Context) -> ListRowMarkerView {
        let view = ListRowMarkerView()
        menu.add(view)
        return view
    }

    func updateNSView(_ view: ListRowMarkerView, context: Context) {
        view.value = value
    }
}
#endif
