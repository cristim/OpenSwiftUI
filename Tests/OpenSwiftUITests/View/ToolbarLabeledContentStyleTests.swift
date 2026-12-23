// Copyright (C) 2026 Lubos Dolezel

import Foundation
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

#if os(macOS)
import AppKit

@MainActor
private final class MarkerView: NSView {
    var id = 0
}

private struct Marker: NSViewRepresentable {
    let id: Int

    func makeNSView(context: Context) -> MarkerView {
        let view = MarkerView(frame: .zero)
        view.id = id
        return view
    }

    func updateNSView(_ view: MarkerView, context: Context) {
        view.id = id
    }
}

@MainActor
private func markers(in view: NSView) -> [MarkerView] {
    ((view as? MarkerView).map { [$0] } ?? []) + view.subviews.flatMap { markers(in: $0) }
}

@MainActor
private func settle(in view: NSView, until condition: () -> Bool) {
    let end = Date().addingTimeInterval(3)
    while !condition() && Date() < end {
        view.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    }
}

@MainActor
private func withHosted<Content: View>(
    _ content: Content,
    check: (NSWindow, NSHostingView<Content>) throws -> Void
) throws {
    let frame = CGRect(x: 0, y: 0, width: 240, height: 120)
    let host = NSHostingView(rootView: content)
    host.frame = frame
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    try check(window, host)
}
#endif

@MainActor
struct ToolbarLabeledContentStyleTests {
    @Test
    func toolbarLabeledContentStyleHasNonNeverBody() {
        #expect(ToolbarLabeledContentStyle.Body.self != Never.self)
    }

    #if os(macOS)
    @Test
    @available(macOS 13.0, *)
    func toolbarContextHidesLabelByDefault() throws {
        let view = LabeledContent {
            Marker(id: 2).frame(width: 24, height: 20)
        } label: {
            Marker(id: 1).frame(width: 40, height: 20)
        }
        .styleContext(.toolbar)

        try withHosted(view) { _, host in
            settle(in: host) { markers(in: host).map(\.id) == [2] }
            #expect(markers(in: host).map(\.id) == [2])
        }
    }

    @Test
    @available(macOS 15.0, *)
    func toolbarContextShowsLabelWhenVisible() throws {
        let view = LabeledContent {
            Marker(id: 2).frame(width: 24, height: 20)
        } label: {
            Marker(id: 1).frame(width: 40, height: 20)
        }
        .labelsVisibility(.visible)
        .styleContext(.toolbar)

        try withHosted(view) { _, host in
            settle(in: host) { markers(in: host).map(\.id) == [1, 2] }
            #expect(markers(in: host).map(\.id) == [1, 2])
        }
    }

    @Test
    @available(macOS 15.0, *)
    func toolbarContextHidesLabelWhenExplicitlyHidden() throws {
        let explicitlyHidden = LabeledContent {
            Marker(id: 2).frame(width: 24, height: 20)
        } label: {
            Marker(id: 1).frame(width: 40, height: 20)
        }
        .labelsVisibility(.hidden)
        .styleContext(.toolbar)

        try withHosted(explicitlyHidden) { _, host in
            settle(in: host) { markers(in: host).map(\.id) == [2] }
            #expect(markers(in: host).map(\.id) == [2])
        }

        let labelsHiddenView = LabeledContent {
            Marker(id: 4).frame(width: 24, height: 20)
        } label: {
            Marker(id: 3).frame(width: 40, height: 20)
        }
        .labelsHidden()
        .styleContext(.toolbar)

        try withHosted(labelsHiddenView) { _, host in
            settle(in: host) { markers(in: host).map(\.id) == [4] }
            #expect(markers(in: host).map(\.id) == [4])
        }
    }

    @Test
    @available(macOS 13.0, *)
    func toolbarItemHostsLabeledContentWithoutCrashing() throws {
        let view = Text("Body")
            .toolbar {
                ToolbarItem {
                    LabeledContent {
                        Marker(id: 2).frame(width: 24, height: 20)
                    } label: {
                        Marker(id: 1).frame(width: 40, height: 20)
                    }
                }
            }

        try withHosted(view) { window, host in
            settle(in: host) { window.toolbar?.items.count == 1 }
            let itemView = try #require(window.toolbar?.items.first?.view)
            settle(in: itemView) { markers(in: itemView).map(\.id) == [2] }
            #expect(markers(in: itemView).map(\.id) == [2])
        }
    }

    @Test
    @available(macOS 15.0, *)
    func toolbarItemShowsLabelWhenVisible() throws {
        let view = Text("Body")
            .toolbar {
                ToolbarItem {
                    LabeledContent {
                        Marker(id: 2).frame(width: 24, height: 20)
                    } label: {
                        Marker(id: 1).frame(width: 40, height: 20)
                    }
                }
            }
            .labelsVisibility(.visible)

        try withHosted(view) { window, host in
            settle(in: host) { window.toolbar?.items.count == 1 }
            let itemView = try #require(window.toolbar?.items.first?.view)
            settle(in: itemView) { markers(in: itemView).map(\.id) == [1, 2] }
            #expect(markers(in: itemView).map(\.id) == [1, 2])
        }
    }
    #endif
}
