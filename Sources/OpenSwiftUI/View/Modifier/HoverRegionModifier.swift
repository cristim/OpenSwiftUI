// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore
#if os(macOS)
import AppKit
#endif

/// Reports the pointer entering and leaving a view.
///
/// Apps built for macOS create this value themselves, so its layout is ABI.
@available(OpenSwiftUI_v1_0, *)
@frozen
public struct _HoverRegionModifier: PrimitiveViewModifier {
    public let callback: (Bool) -> Void

    @inlinable
    public init(_ callback: @escaping (Bool) -> Void) {
        self.callback = callback
    }

    nonisolated public static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        #if os(macOS)
        HoverTrackingModifier._makeView(modifier: modifier.unsafeBitCast(to: HoverTrackingModifier.self), inputs: inputs, body: body)
        #else
        body(_Graph(), inputs)
        #endif
    }

    nonisolated public static func _makeViewList(
        modifier: _GraphValue<Self>,
        inputs: _ViewListInputs,
        body: @escaping (_Graph, _ViewListInputs) -> _ViewListOutputs
    ) -> _ViewListOutputs {
        #if os(macOS)
        HoverTrackingModifier._makeViewList(modifier: modifier.unsafeBitCast(to: HoverTrackingModifier.self), inputs: inputs, body: body)
        #else
        body(_Graph(), inputs)
        #endif
    }
}

@available(*, unavailable)
extension _HoverRegionModifier: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Adds an action to perform when the pointer enters or leaves this view's frame. Only macOS reports this so far.
    ///
    /// - Parameter action: The action to perform. It receives `true` when the pointer enters the frame and
    ///   `false` when it leaves.
    @inlinable
    nonisolated public func onHover(perform action: @escaping (Bool) -> Void) -> some View {
        modifier(_HoverRegionModifier(action))
    }
}

#if os(macOS)
/// The same layout as `_HoverRegionModifier`, whose graph value is reinterpreted as this type.
@available(OpenSwiftUI_v1_0, *)
private struct HoverTrackingModifier: ViewModifier {
    let callback: (Bool) -> Void

    func body(content: Content) -> some View {
        content.background {
            HoverTracker(callback: callback)
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct HoverTracker: NSViewRepresentable, NonDrawingPlatformView {
    let callback: (Bool) -> Void

    func makeNSView(context: Context) -> TrackingView {
        TrackingView(frame: .zero)
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.callback = callback
    }

    static func dismantleNSView(_ view: TrackingView, coordinator: ()) {
        view.stopTracking()
    }

    final class TrackingView: NSView {
        var callback: ((Bool) -> Void)?
        private var area: NSTrackingArea?

        override init(frame: NSRect) {
            super.init(frame: frame)
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            self.area = area
        }

        /// A tracking area may retain its owner, so this view would never be freed while it has one.
        func stopTracking() {
            callback = nil
            if let area {
                removeTrackingArea(area)
            }
            area = nil
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func mouseEntered(with event: NSEvent) { callback?(true) }

        override func mouseExited(with event: NSEvent) { callback?(false) }
    }
}
#endif
