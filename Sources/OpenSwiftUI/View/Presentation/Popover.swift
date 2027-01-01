// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore
public import Foundation

#if os(macOS)
import AppKit
import Dispatch
import CoreGraphics
#endif

/// A point or rectangle on the view that presents a popover.
@available(OpenSwiftUI_v1_0, *)
public enum PopoverAttachmentAnchor {
    case rect(Anchor<CGRect>.Source)
    case point(UnitPoint)
}

#if os(macOS)
@available(OpenSwiftUI_v1_0, *)
extension View {
    nonisolated public func popover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        background {
            PopoverHost(isPresented: isPresented, anchor: attachmentAnchor, edge: arrowEdge, content: content)
        }
    }

    nonisolated public func popover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        popover(isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge ?? .top, content: content)
    }

    /// Presents a popover for as long as `item` has a value. A value with another identity gets new content.
    nonisolated public func popover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        popover(isPresented: item.isPresent(), attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge) {
            if let value = item.wrappedValue {
                content(value).id(value.id)
            }
        }
    }

    nonisolated public func popover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        popover(item: item, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge ?? .top, content: content)
    }
}

/// The root of the popover's own hosting view, where the preferences of the popover content arrive.
private struct PopoverRoot<Content: View>: View {
    var content: Content
    var dismissDisabledChanged: (Bool) -> Void

    var body: some View {
        content.onPreferenceChange(InteractiveDismissDisabledKey.self, perform: dismissDisabledChanged)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct PopoverHost<Content: View>: NSViewRepresentable, NonDrawingPlatformView {
    var isPresented: Binding<Bool>
    var anchor: PopoverAttachmentAnchor
    var edge: Edge
    var content: () -> Content

    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.keys = PreferenceKeys()
    }

    func makeNSView(context: Context) -> AnchorView {
        AnchorView()
    }

    func updateNSView(_ view: AnchorView, context: Context) {
        // A host gets this only later, and a change made until then must still reach the anchor.
        context.environment.dependOnAllValues()
        view.configuration = (self, context.environment)
        view.scheduleUpdate()
    }

    static func dismantleNSView(_ view: AnchorView, coordinator: ()) {
        view.configuration = nil
        view.close()
    }

    final class AnchorView: NSView, NSPopoverDelegate {
        var configuration: (PopoverHost, EnvironmentValues)?
        private var popover: NSPopover?
        private var controller: NSHostingController<PopoverRoot<Content>>?
        private var position: CGRect?
        private var preferredEdge: NSRectEdge?
        private var updateScheduled = false

        // The NSRectEdge values are shared by both SDKs even when imported case names differ.
        private enum RectEdge: UInt {
            case minX = 0, minY = 1, maxX = 2, maxY = 3
        }

        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleUpdate()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            scheduleUpdate()
        }

        func scheduleUpdate() {
            guard !updateScheduled else { return }
            updateScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.updateScheduled = false
                self.updatePresentation()
            }
        }

        func close() {
            popover?.delegate = nil
            popover?.close()
            popover = nil
            controller = nil
            position = nil
            preferredEdge = nil
        }

        func popoverDidClose(_ notification: Notification) {
            guard let popover, notification.object as? NSPopover === popover else { return }
            close()
            configuration?.0.isPresented.wrappedValue = false
        }

        private func updatePresentation() {
            guard let (configuration, environment) = configuration,
                  configuration.isPresented.wrappedValue, window != nil,
                  bounds.width > 0, bounds.height > 0 else {
                close()
                return
            }

            let popover: NSPopover
            if let presentation = self.popover {
                popover = presentation
            } else {
                popover = NSPopover()
                popover.behavior = .transient
                popover.delegate = self
            }
            let root = PopoverRoot(content: configuration.content()) { [weak popover] disabled in
                popover?.behavior = disabled ? .applicationDefined : .transient
            }
            let controller: NSHostingController<PopoverRoot<Content>>
            if let current = self.controller {
                controller = current
                controller.rootView = root
            } else {
                controller = NSHostingController(rootView: root)
                popover.contentViewController = controller
                self.controller = controller
                self.popover = popover
            }
            var presentedEnvironment = environment
            presentedEnvironment.listSymbolColor = nil
            if #available(OpenSwiftUI_v5_0, *) {
                presentedEnvironment.backgroundProminence = .standard
            }
            controller.host.environmentOverride = presentedEnvironment
            let ideal = controller.view.intrinsicContentSize
            let size = CGSize(width: max(1, ideal.width), height: max(1, ideal.height))
            let rect = positioningRect(for: configuration.anchor, direction: environment.layoutDirection)
            let leftToRight = environment.layoutDirection == .leftToRight
            let geometryEdge: RectEdge = switch configuration.edge {
            case .top: .minY
            case .bottom: .maxY
            case .leading: leftToRight ? .minX : .maxX
            case .trailing: leftToRight ? .maxX : .minX
            }
            guard let edge = NSRectEdge(rawValue: .init(geometryEdge.rawValue)) as NSRectEdge? else { return }
            if !popover.isShown || position != rect || preferredEdge != edge || popover.contentSize != size {
                popover.contentSize = size
                popover.show(relativeTo: rect, of: self, preferredEdge: edge)
                position = rect
                preferredEdge = edge
            }
        }

        private func positioningRect(for anchor: PopoverAttachmentAnchor, direction: LayoutDirection) -> CGRect {
            switch anchor {
            case let .rect(source):
                var rect = source.localRect(in: bounds.size)
                if direction == .rightToLeft {
                    rect.origin.x = bounds.width - rect.maxX
                }
                return rect.offsetBy(dx: bounds.minX, dy: bounds.minY)
            case let .point(point):
                let x = direction == .leftToRight ? point.x : 1 - point.x
                let origin = CGPoint(x: bounds.minX + x * bounds.width, y: bounds.minY + point.y * bounds.height)
                return CGRect(origin: origin, size: CGSize(width: 1, height: 1))
            }
        }
    }
}
#endif
