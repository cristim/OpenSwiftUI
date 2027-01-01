// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore
import AppKit
public import Foundation

/// Where a pointer is relative to a view that follows hovering.
@available(OpenSwiftUI_v5_0, *)
@frozen
public enum HoverPhase: Equatable {
    case active(CGPoint)
    case ended
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Calls `action` as the pointer moves over this view and when it leaves. The location is in the view's own
    /// coordinates, or in the window content's for the global coordinate space; a named space is treated as local.
    nonisolated public func onContinuousHover(
        coordinateSpace: some CoordinateSpaceProtocol = .local,
        perform action: @escaping (HoverPhase) -> Void
    ) -> some View {
        let space = coordinateSpace.coordinateSpace
        return overlay {
            ContinuousHoverHost(space: space, action: action)
        }
    }

    /// The same for a `CoordinateSpace` value, the signature of macOS 13.
    @_disfavoredOverload
    nonisolated public func onContinuousHover(
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping (HoverPhase) -> Void
    ) -> some View {
        overlay {
            ContinuousHoverHost(space: coordinateSpace, action: action)
        }
    }
}

@available(OpenSwiftUI_v5_0, *)
private struct ContinuousHoverHost: NSViewRepresentable, NonDrawingPlatformView {
    var space: CoordinateSpace
    var action: (HoverPhase) -> Void

    func makeNSView(context: Context) -> HoverView {
        HoverView()
    }

    func updateNSView(_ view: HoverView, context: Context) {
        view.space = space
        view.action = action
    }

    final class HoverView: NSView {
        var space: CoordinateSpace = .local
        var action: ((HoverPhase) -> Void)?
        private var area: NSTrackingArea?

        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area {
                removeTrackingArea(area)
            }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            self.area = area
        }

        override func mouseEntered(with event: NSEvent) { report(event) }

        override func mouseMoved(with event: NSEvent) { report(event) }

        override func mouseExited(with event: NSEvent) { action?(.ended) }

        private func report(_ event: NSEvent) {
            var location = convert(event.locationInWindow, from: nil)
            if case .global = space, let contentView = window?.contentView {
                location = contentView.convert(event.locationInWindow, from: nil)
                if !contentView.isFlipped {
                    location.y = contentView.bounds.height - location.y
                }
            }
            action?(.active(location))
        }
    }
}
#endif
