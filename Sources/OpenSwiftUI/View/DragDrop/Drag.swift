// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Dispatch
public import Foundation
public import OpenSwiftUICore

@available(OpenSwiftUI_v3_0, *)
extension View {
    /// Makes the view the source of a drag, shown with a preview.
    ///
    /// - Parameters:
    ///   - data: Returns the dragged item. It is called once, when a drag starts.
    ///   - preview: The image that follows the pointer. It is drawn outside the view, so it has default
    ///     environment values, not the view's.
    nonisolated public func onDrag<V>(
        _ data: @escaping () -> NSItemProvider,
        @ViewBuilder preview: () -> V
    ) -> some View where V: View {
        modifier(DragModifier(data: data, preview: preview()))
    }
}

@available(OpenSwiftUI_v3_0, *)
nonisolated private struct DragModifier<Preview: View>: ViewModifier {
    var data: () -> NSItemProvider
    var preview: Preview
    @State private var source = DragSource()

    init(data: @escaping () -> NSItemProvider, preview: Preview) {
        self.data = data
        self.preview = preview
    }

    @MainActor
    func body(content: Content) -> some View {
        content
            .background(DragAnchor(source: source))
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        source.dragged(
                            from: value.startLocation,
                            event: NSApplication.shared.currentEvent,
                            data: data,
                            preview: { [preview] scale in Self.image(of: preview, scale: scale) }
                        )
                    }
                    .onEnded { _ in source.released() }
            )
    }

    @MainActor
    private static func image(of preview: Preview, scale: CGFloat) -> NSImage? {
        // ImageRenderer exists only in Darling's build.
        #if OPENSWIFTUI_DARLING
        let renderer = ImageRenderer(content: preview)
        renderer.scale = scale
        guard let image = renderer.cgImage else { return nil }
        let size = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        return NSImage(cgImage: image, size: size)
        #else
        return nil
        #endif
    }
}

@available(OpenSwiftUI_v3_0, *)
nonisolated private struct DragAnchor: NSViewRepresentable {
    var source: DragSource

    init(source: DragSource) {
        self.source = source
    }

    @MainActor
    func makeNSView(context: Context) -> DragAnchorView {
        DragAnchorView(frame: .zero)
    }

    @MainActor
    func updateNSView(_ view: DragAnchorView, context: Context) {
        source.view = view
    }
}

private final class DragAnchorView: NSView {
    // The pointer's events go to the content.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// One view's drags: from the movement of a press to the end of the AppKit dragging session.
@preconcurrency @MainActor
final class DragSource: NSObject {
    weak var view: NSView?

    var isButtonDown: @MainActor () -> Bool = { NSEvent.pressedMouseButtons & 1 != 0 }

    var beginSession: @MainActor (NSView, [NSDraggingItem], NSEvent, DragSource) -> Bool = { view, items, event, source in
        let session: NSDraggingSession? = view.beginDraggingSession(with: items, event: event, source: source)
        return session != nil
    }

    // Where the press that asked for the data began. It tells that press's later changes from a new press.
    private var pressStart: CGPoint?
    private var pressCount = 0
    private var dragEvent: NSEvent?
    private var recognizers: [NSGestureRecognizer] = []
    private weak var sessionWindow: NSWindow?
    // A load begun before any session ended is stale: with nested sources, the first to load wins.
    private static var endedSessions = 0
    // Set while a session runs, so that the source outlives a removed view.
    private var sessionSelf: DragSource?

    override nonisolated init() {
        super.init()
    }

    func dragged(
        from start: CGPoint,
        event: NSEvent?,
        data: () -> NSItemProvider,
        preview: @escaping @MainActor (CGFloat) -> NSImage?
    ) {
        if let event, event.type == .leftMouseDragged {
            dragEvent = event
        }
        guard pressStart != start else { return }
        pressStart = start
        pressCount += 1
        let press = pressCount
        let ended = Self.endedSessions
        Self.load(data()) { representations in
            guard ended == Self.endedSessions else { return }
            self.start(representations, press: press, preview: preview)
        }
    }

    func released() {
        pressStart = nil
        pressCount += 1
        dragEvent = nil
    }

    private func start(
        _ representations: [(type: String, data: Data)],
        press: Int,
        preview: @MainActor (CGFloat) -> NSImage?
    ) {
        guard press == pressCount else { return }
        guard !representations.isEmpty else {
            Log.runtimeIssues("onDrag: nothing of the item could be loaded, so no drag started")
            return
        }
        guard isButtonDown(), let view, let window = view.window, let dragEvent else { return }

        let item = NSPasteboardItem()
        for representation in representations {
            _ = item.setData(representation.data, forType: NSPasteboard.PasteboardType(rawValue: representation.type))
        }
        let image = preview(window.backingScaleFactor) ?? placeholder(size: view.bounds.size)
        // AppKit raises on an empty dragging frame.
        let size = CGSize(width: max(1, image.size.width), height: max(1, image.size.height))
        let point = view.convert(dragEvent.locationInWindow, from: nil)
        let draggingItem = NSDraggingItem(pasteboardWriter: item)
        draggingItem.setDraggingFrame(
            CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height),
            contents: image
        )

        // Found now: the view may be gone when the session ends.
        recognizers = sequence(first: view) { $0.superview }.flatMap { Self.hostRecognizers(of: $0) }
        sessionWindow = window
        sessionSelf = self
        if !beginSession(view, [draggingItem], dragEvent, self) {
            sessionSelf = nil
            recognizers = []
        }
    }

    // Only the hosting views' recognizers: they have no action, so cancelling them calls none of the app's.
    private static func hostRecognizers(of view: NSView) -> [NSGestureRecognizer] {
        view.gestureRecognizers.filter { $0 is AppKitGestureRecognizer }
    }

    private static func hostRecognizers(under view: NSView) -> [NSGestureRecognizer] {
        hostRecognizers(of: view) + view.subviews.flatMap { Self.hostRecognizers(under: $0) }
    }

    private func placeholder(size: CGSize) -> NSImage {
        let size = CGSize(width: max(1, size.width), height: max(1, size.height))
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.gray.set()
        NSBezierPath.fill(CGRect(origin: .zero, size: size))
        image.unlockFocus()
        return image
    }

    func sessionEnded() {
        // The drag took the release, so the gestures are still in the press. Disabling cancels a recognizer
        // that began; one still possible only forgets the press when it is reset. The press may be in a
        // hosting view inside the dragged view (a scroll view's content), so the window is searched too.
        let inWindow = sessionWindow?.contentView.map { Self.hostRecognizers(under: $0) } ?? []
        for recognizer in recognizers + inWindow {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
            recognizer.reset()
        }
        recognizers = []
        sessionSelf = nil
        Self.endedSessions += 1
        released()
    }

    /// Loads every representation off the main thread, which an item's load handler may block.
    nonisolated private static func load(
        _ provider: NSItemProvider,
        completion: @escaping @MainActor ([(type: String, data: Data)]) -> Void
    ) {
        nonisolated(unsafe) let provider = provider
        DispatchQueue.global(qos: .userInitiated).async {
            let types = (provider.registeredTypeIdentifiers as [Any]).compactMap { $0 as? String }
            let loaded = LoadedRepresentations()
            let group = DispatchGroup()
            for type in types {
                group.enter()
                if type == "public.file-url" {
                    // Not the data: Darling's provider answers that with the file's contents.
                    provider.loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                        loaded.set(Self.fileURLData(item), for: type)
                        group.leave()
                    }
                } else {
                    _ = provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
                        loaded.set(data, for: type)
                        group.leave()
                    }
                }
            }
            group.notify(queue: .global(qos: .userInitiated)) {
                let representations = types.compactMap { type in
                    loaded.data(for: type).map { (type: type, data: $0) }
                }
                DispatchQueue.main.async {
                    completion(representations)
                }
            }
        }
    }

    nonisolated private static func fileURLData(_ item: Any?) -> Data? {
        if let url = item as? URL {
            return Data(url.absoluteString.utf8)
        }
        return item as? Data
    }
}

extension DragSource: @preconcurrency NSDraggingSource {
    func draggingSession(
        _ session: NSDraggingSession,
        sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        .copy
    }

    @objc(draggingSession:endedAtPoint:operation:)
    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        sessionEnded()
    }
}

private final class LoadedRepresentations: @unchecked Sendable {
    private let lock = NSLock()
    private var loaded: [String: Data] = [:]

    func set(_ data: Data?, for type: String) {
        lock.lock()
        defer { lock.unlock() }
        loaded[type] = data
    }

    func data(for type: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return loaded[type]
    }
}
#endif
