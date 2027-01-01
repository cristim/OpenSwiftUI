// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
@_spi(Private)
public import OpenSwiftUICore
import AppKit
import Dispatch
import Foundation

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Presents a modal sheet in the containing window while the binding is true.
    nonisolated public func sheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        background {
            SheetHost(isPresented: isPresented, onDismiss: onDismiss, content: content)
        }
    }
}

/// A dismiss action scoped to the currently presented sheet.
@available(OpenSwiftUI_v3_0, *)
public struct DismissAction: Sendable {
    fileprivate var action: @MainActor @Sendable () -> Void

    @MainActor
    public func callAsFunction() {
        action()
    }
}

@available(OpenSwiftUI_v3_0, *)
extension EnvironmentValues {
    public var dismiss: DismissAction {
        self[SheetDismissKey.self]
    }

    public var isPresented: Bool {
        self[IsSheetPresentedKey.self]
    }

    /// Whether the view is currently presented inside a sheet.
    public var isSheetPresented: Bool {
        self[IsSheetPresentedKey.self]
    }
}

/// Whether a view is presented, and a way to dismiss it.
@available(OpenSwiftUI_v1_0, *)
public struct PresentationMode {
    public internal(set) var isPresented: Bool

    /// Dismisses the view if it is presented.
    public mutating func dismiss() {
        isPresented = false
    }
}

@available(*, unavailable)
extension PresentationMode: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension EnvironmentValues {
    /// The presentation of the view that reads it. New code uses `isPresented` and `dismiss`.
    public var presentationMode: Binding<PresentationMode> {
        let isPresented = self[IsSheetPresentedKey.self]
        guard #available(OpenSwiftUI_v3_0, *) else {
            return .constant(PresentationMode(isPresented: isPresented))
        }
        let dismiss = self[SheetDismissKey.self]
        return Binding(
            get: { PresentationMode(isPresented: isPresented) },
            set: { mode in
                guard isPresented, !mode.isPresented else { return }
                if Thread.isMainThread {
                    MainActor.assumeIsolated { dismiss() }
                } else {
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { dismiss() }
                    }
                }
            }
        )
    }
}

@available(OpenSwiftUI_v3_0, *)
private struct SheetDismissKey: EnvironmentKey {
    static let defaultValue = DismissAction(action: {})
}

private struct IsSheetPresentedKey: EnvironmentKey {
    static let defaultValue = false
}

/// The root view of a sheet: its content in front of the background that the content asks for.
@available(OpenSwiftUI_v1_0, *)
private struct SheetRoot<Content: View>: View {
    var content: Content

    var body: some View {
        if #available(OpenSwiftUI_v4_4, *) {
            // One view, so that the background is behind all of the content when that is several views.
            _UnaryViewAdaptor(content).backgroundPreferenceValue(PresentationBackgroundKey.self) { style in
                if let style {
                    Rectangle().fill(style).ignoresSafeArea()
                }
            }
        } else {
            content
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
nonisolated private struct SheetHost<Content: View>: NSViewRepresentable, NonDrawingPlatformView {
    var isPresented: Binding<Bool>
    var onDismiss: (() -> Void)?
    var content: () -> Content

    init(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)?,
        content: @escaping () -> Content
    ) {
        self.isPresented = isPresented
        self.onDismiss = onDismiss
        self.content = content
    }

    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.keys = PreferenceKeys()
    }

    @MainActor
    func makeNSView(context: Context) -> Anchor {
        Anchor()
    }

    @MainActor
    func updateNSView(_ view: Anchor, context: Context) {
        // A host gets this only later, and a change made until then must still reach the anchor.
        context.environment.dependOnAllValues()
        let presented = isPresented.wrappedValue
        view.configuration = (self, context.environment, presented)
        view.scheduleUpdate()
    }

    @MainActor
    static func dismantleNSView(_ view: Anchor, coordinator: ()) {
        view.configuration = nil
        view.scheduleUpdate()
    }

    final class Anchor: NSView {
        var configuration: (SheetHost, EnvironmentValues, Bool)? {
            didSet {
                if oldValue?.2 != configuration?.2 {
                    requestGeneration &+= 1
                }
            }
        }
        private var requestGeneration: UInt64 = 0
        private var session: Session?
        private var pendingSheetEnd: (window: NSWindow, token: any NSObjectProtocol)?
        private var scheduled = false

        override var intrinsicContentSize: NSSize { .zero }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleUpdate()
        }

        func scheduleUpdate() {
            guard !scheduled else { return }
            scheduled = true
            DispatchQueue.main.async {
                self.scheduled = false
                self.updatePresentation()
            }
        }

        private func stopWaitingForSheet() {
            guard let pendingSheetEnd else { return }
            NotificationCenter.default.removeObserver(pendingSheetEnd.token)
            self.pendingSheetEnd = nil
        }

        private func waitForAttachedSheet(in window: NSWindow) {
            guard pendingSheetEnd?.window !== window else { return }
            stopWaitingForSheet()
            let token = NotificationCenter.default.addObserver(
                forName: NSWindow.didEndSheetNotification, object: window, queue: nil
            ) { [weak self] _ in
                DispatchQueue.main.async { self?.scheduleUpdate() }
            }
            pendingSheetEnd = (window, token)
        }

        @MainActor
        private func updatePresentation() {
            guard let (host, environment, presented) = configuration,
                  presented, host.isPresented.wrappedValue, let window else {
                stopWaitingForSheet()
                session?.requestEnd()
                return
            }
            if let session {
                if session.parent !== window {
                    session.requestEnd()
                } else if window.attachedSheet === session.sheet {
                    session.update(host: host, environment: environment)
                }
                return
            }
            guard window.attachedSheet == nil else {
                waitForAttachedSheet(in: window)
                return
            }
            stopWaitingForSheet()
            let session = Session(parent: window, host: host, environment: environment)
            self.session = session
            let generation = requestGeneration
            window.beginSheet(session.sheet) { [weak self, session] _ in
                DispatchQueue.main.async {
                    if self?.session === session {
                        self?.session = nil
                    }
                    // A completion can arrive after a new presentation request.
                    session.finish(mayResetBinding: self?.requestGeneration == generation)
                    self?.scheduleUpdate()
                }
            }
        }
    }

    @MainActor
    final class Session {
        weak var parent: NSWindow?
        let sheet = NSWindow(
            contentRect: .zero, styleMask: [.titled],
            backing: .buffered, defer: true
        )
        private let controller: NSHostingController<SheetRoot<Content>>
        private var binding: Binding<Bool>
        private var onDismiss: (() -> Void)?
        private var ending = false

        init(parent: NSWindow, host: SheetHost, environment: EnvironmentValues) {
            self.parent = parent
            controller = NSHostingController(rootView: SheetRoot(content: host.content()))
            binding = host.isPresented
            sheet.isReleasedWhenClosed = false
            sheet.contentViewController = controller
            updateEnvironment(environment)
            onDismiss = host.onDismiss
            updateSheetSize()
        }

        func update(host: SheetHost, environment: EnvironmentValues) {
            guard !ending else { return }
            binding = host.isPresented
            onDismiss = host.onDismiss
            updateEnvironment(environment)
            controller.rootView = SheetRoot(content: host.content())
            updateSheetSize()
        }

        private func updateSheetSize() {
            let ideal = preferredSize()
            guard ideal.width.isFinite, ideal.height.isFinite else { return }
            let size = NSSize(width: max(1, ideal.width), height: max(1, ideal.height))
            if sheet.contentView?.frame.size != size {
                sheet.setContentSize(size)
            }
        }

        private func preferredSize() -> CGSize {
            let host = controller.host
            guard #available(OpenSwiftUI_v6_0, *),
                  let sizing = host.preferenceValue(PresentationSizingPreferenceKey.self) else {
                limitToContent(true)
                return host.idealSize()
            }
            let root = PresentationSizingRoot { proposal in
                host.sizeThatFits(_ProposedSize(width: proposal.width, height: proposal.height))
            }
            let proposed = sizing.proposedSize(for: root, context: PresentationSizingContext(containerSize: .zero))
            limitToContent(sizing is FittedPresentationSizing || (proposed.width == nil && proposed.height == nil))
            // The sizing chooses what the content is offered, and the sheet takes the size of the content.
            return root.sizeThatFits(proposed)
        }

        /// The largest size of a text is one long line, so a sheet with another width must not be cut to it.
        private func limitToContent(_ limited: Bool) {
            guard #available(OpenSwiftUI_v4_0, *) else { return }
            let host = controller.host
            guard host.sizingOptions.contains(.maxSize) != limited else { return }
            if limited {
                host.sizingOptions.insert(.maxSize)
            } else {
                host.sizingOptions.remove(.maxSize)
                sheet.contentMaxSize = NSSize(
                    width: CGFloat.greatestFiniteMagnitude,
                    height: CGFloat.greatestFiniteMagnitude
                )
            }
        }

        private func updateEnvironment(_ environment: EnvironmentValues) {
            var environment = environment
            environment.listSymbolColor = nil
            if #available(OpenSwiftUI_v5_0, *) {
                environment.backgroundProminence = .standard
            }
            if #available(macOS 12.0, *) {
                environment[IsSheetPresentedKey.self] = true
                environment[SheetDismissKey.self] = DismissAction { [weak self] in
                    self?.dismiss()
                }
            }
            controller.host.environmentOverride = environment
        }

        func requestEnd() {
            guard !ending, let parent, parent.attachedSheet === sheet else { return }
            ending = true
            parent.endSheet(sheet)
        }

        private func dismiss() {
            guard !ending, parent?.attachedSheet === sheet else { return }
            binding.wrappedValue = false
            requestEnd()
        }

        func finish(mayResetBinding: Bool) {
            if mayResetBinding, !ending, binding.wrappedValue {
                binding.wrappedValue = false
            }
            let callback = onDismiss
            onDismiss = nil
            callback?()
        }
    }
}
#endif
