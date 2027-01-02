// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// The look of the pointer while it is over a view.
///
/// Set it with `View/pointerStyle(_:)`.
@available(OpenSwiftUI_v6_0, *)
public struct PointerStyle: Sendable {
    private enum Storage {
        case link
    }

    private let storage: Storage

    /// A pointing hand, for content that opens a link when clicked.
    public static let link = PointerStyle(storage: .link)

    var cursor: NSCursor {
        switch storage {
        case .link: .pointingHand
        }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Sets the look of the pointer while it is over this view.
    ///
    /// A style set inside this view takes precedence where that inner view is.
    ///
    /// - Parameter style: The style to use, or `nil` to leave the pointer as it is.
    nonisolated public func pointerStyle(_ style: PointerStyle?) -> some View {
        background { CursorArea(cursor: style?.cursor) }
    }
}

/// Shows a cursor while the pointer is over its bounds. It takes no clicks.
@available(OpenSwiftUI_v1_0, *)
struct CursorArea: NSViewRepresentable, NonDrawingPlatformView {
    let cursor: NSCursor?

    func makeNSView(context: Context) -> CursorView {
        CursorView()
    }

    func updateNSView(_ view: CursorView, context: Context) {
        guard view.cursor != cursor else { return }
        view.cursor = cursor
        view.window?.invalidateCursorRects(for: view)
    }

    final class CursorView: NSView {
        var cursor: NSCursor?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func resetCursorRects() {
            guard let cursor else { return }
            addCursorRect(bounds, cursor: cursor)
        }
    }
}
#endif
