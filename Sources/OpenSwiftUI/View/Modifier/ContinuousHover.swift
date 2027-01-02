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
            ContinuousHoverPlatformHost(space: space, action: action)
        }
    }

    /// The same for a `CoordinateSpace` value, the signature of macOS 13.
    @_disfavoredOverload
    nonisolated public func onContinuousHover(
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping (HoverPhase) -> Void
    ) -> some View {
        overlay {
            ContinuousHoverPlatformHost(space: coordinateSpace, action: action)
        }
    }
}

@available(OpenSwiftUI_v5_0, *)
private struct ContinuousHoverPlatformHost: View {
    @Environment(\.isHostedByCALayer) private var isHostedByCALayer
    var space: CoordinateSpace
    var action: (HoverPhase) -> Void

    var body: some View {
        if isHostedByCALayer {
            LayerContinuousHoverRegion(space: space, action: action)
        } else {
            ContinuousHoverHost(space: space, action: action)
        }
    }
}

@available(OpenSwiftUI_v5_0, *)
private final class LayerContinuousHoverController {
    weak var registry: LayerHoverRegistry?
    var frame: CGRect = .zero
    var space: CoordinateSpace = .local
    var action: ((HoverPhase) -> Void)?
    var isActive: Bool = true

    func sync(in registry: LayerHoverRegistry?, frame: CGRect, space: CoordinateSpace, action: @escaping (HoverPhase) -> Void) {
        if let old = self.registry, old !== registry {
            old.remove(id: ObjectIdentifier(self))
        }
        self.registry = registry
        self.frame = frame
        self.space = space
        self.action = action
        guard isActive else { return }
        register()
    }

    func setActive(_ active: Bool) {
        guard isActive != active else { return }
        isActive = active
        if active {
            register()
        } else {
            registry?.remove(id: ObjectIdentifier(self))
        }
    }

    private func register() {
        guard let registry else { return }
        registry.update(id: ObjectIdentifier(self), frame: frame, isContinuous: true) { [weak self] point, currentFrame in
            guard let self else { return }
            guard let point else {
                self.action?(.ended)
                return
            }
            if case .global = self.space {
                self.action?(.active(point))
            } else {
                self.action?(.active(CGPoint(x: point.x - currentFrame.origin.x, y: point.y - currentFrame.origin.y)))
            }
        }
    }

    deinit {
        registry?.remove(id: ObjectIdentifier(self))
    }
}

@available(OpenSwiftUI_v5_0, *)
private struct LayerContinuousHoverRegion: View {
    @Environment(\.layerHoverRegistry) private var registry
    @State private var controller = LayerContinuousHoverController()
    var space: CoordinateSpace
    var action: (HoverPhase) -> Void

    var body: some View {
        GeometryReader { proxy -> Color in
            controller.sync(in: registry, frame: proxy.frame(in: .global), space: space, action: action)
            return Color.clear
        }
        .onAppear {
            controller.setActive(true)
        }
        .onDisappear {
            controller.setActive(false)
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
