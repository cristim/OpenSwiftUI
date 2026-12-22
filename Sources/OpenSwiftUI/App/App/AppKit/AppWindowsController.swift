//
//  AppWindowsController.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 72F61A03E62F0A97E0761B990CF02152 (SwiftUI)

#if os(macOS)
import AppKit
import Dispatch
import Foundation
import OpenAttributeGraphShims
import OpenSwiftUICore

// MARK: - AppWindowsController [WIP]

@preconcurrency
@MainActor
final class AppWindowsController {
    // Set by AppDelegate: OpenWindowAction has no state of its own.
    static weak var shared: AppWindowsController?

    private struct Entry {
        let key: Int
        let sceneID: SceneID
        let windowController: NSWindowController
        let presentedValue: PresentedWindowValue
        // The window's environment holds these weakly.
        let sceneStorageValues: SceneStorageValues
        // nil for a window that is not saved.
        let sceneStorageKey: String?
        let closeObserver: any NSObjectProtocol
    }

    private let graph: AppGraph
    let sceneStorageStore: SceneStorageStore
    private var entries: [Entry] = []
    private var nextKey = 0

    init(graph: AppGraph, defaults: UserDefaults = .standard) {
        self.graph = graph
        sceneStorageStore = SceneStorageStore(defaults: defaults)
    }

    static func open(id: String) {
        afterUpdate { controller in
            guard let item = controller.graph.rootSceneList?.windowScene(id: id) else {
                Log.runtimeIssues("No window scene matches openWindow(id: %@)", [id])
                return
            }
            // A Window scene has at most one window; a window group opens another.
            if case .singleWindow = item.value {
                controller.presentOnce(item)
            } else {
                controller.present(item)
            }
        }
    }

    static func openSettings() {
        afterUpdate { controller in
            guard let item = controller.graph.rootSceneList?.settingsItem else {
                Log.runtimeIssues("The app declares no Settings scene")
                return
            }
            controller.presentOnce(item)
        }
    }

    static func open<D>(id: String, value: D) where D: Decodable & Encodable & Hashable {
        afterUpdate { controller in
            guard let item = controller.graph.rootSceneList?.windowGroup(id: id, presenting: D.self) else {
                Log.runtimeIssues("No window group matches openWindow(id: %@, value:) for this type of value", [id])
                return
            }
            let value = AnyHashable(value)
            // Compare with what each window presents now, which its content may have changed.
            let entry = controller.entries.first {
                $0.sceneID == item.id && $0.presentedValue.value == value
            }
            if let window = entry?.windowController.window {
                window.makeKeyAndOrderFront(nil)
            } else {
                controller.present(item, value: value)
            }
        }
    }

    private static func afterUpdate(_ body: @escaping @MainActor (AppWindowsController) -> Void) {
        // Calls arrive from view bodies and under the update lock, where building another view graph is re-entrant.
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard let controller = shared else {
                    Log.runtimeIssues("openWindow needs a running OpenSwiftUI app")
                    return
                }
                Update.ensure {
                    body(controller)
                }
            }
        }
    }

    /// Brings the scene's window to the front, or shows one if it has none.
    private func presentOnce(_ item: SceneList.Item) {
        if let window = entries.first(where: { $0.sceneID == item.id })?.windowController.window {
            window.makeKeyAndOrderFront(nil)
        } else {
            present(item)
        }
    }

    /// Shows a new window for a scene. The caller holds the update lock.
    func present(_ item: SceneList.Item, value: AnyHashable? = nil) {
        let presentedValue = PresentedWindowValue(value)
        let sizingOptions = item.sizingOptions
        let maximumFrameLength: CGFloat? = sizingOptions.contains(.maxSize) ? nil : .infinity
        // One window of a scene at a time is saved: one opened without a value while no other is.
        let isStored = value == nil && !entries.contains { $0.sceneID == item.id && $0.sceneStorageKey != nil }
        let sceneStorageKey = isStored
            ? SceneStorageStore.key(for: item.id, in: graph.rootSceneList?.items ?? [])
            : nil
        let sceneStorageValues = sceneStorageStore.values(forKey: sceneStorageKey)
        let rootView = item.value.view
            .environment(\.presentedWindowValue, presentedValue)
            .rootEnvironment(sceneStorageValues: sceneStorageValues, sceneID: item.id)
            .frame(maxWidth: maximumFrameLength, maxHeight: maximumFrameLength)
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.sizingOptions = sizingOptions
        hostingController.host.frame.size = item.defaultSize ?? WindowSizeConstants.defaultProposedSize.fixingUnspecifiedDimensions()
        /* OpenSwiftUI Addition Begin */
        if let rendererConfiguration = graph.rendererConfiguration {
            hostingController._rendererConfiguration = rendererConfiguration
        }
        /* OpenSwiftUI Addition End */
        hostingController.host.inheritedEnvironment = item.environment
        let windowController = WindowController(hostingController, item: item)
        guard let window = windowController.window else {
            preconditionFailure("loadWindow() made no window")
        }
        switch item.value {
        case let .singleWindow(configuration):
            if let title = configuration.title {
                window.title = title.resolveString(in: item.environment)
            }
        case .settings:
            window.title = "\(currentAppName()) Settings"
        case .windowGroup:
            break
        }
        // The window controller owns the window.
        window.isReleasedWhenClosed = false
        // Only further windows of a scene cascade, so that the first keeps the scene's position.
        if let previous = entries.last(where: { $0.sceneID == item.id })?.windowController.window,
           let visibleFrame = (previous.screen ?? NSScreen.main)?.visibleFrame {
            window.setFrameTopLeftPoint(type(of: windowController).cascadedTopLeft(
                after: previous.frame,
                size: window.frame.size,
                in: visibleFrame
            ))
        }
        let key = nextKey
        nextKey += 1
        let closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.windowWillClose(key)
            }
        }
        entries.append(Entry(
            key: key,
            sceneID: item.id,
            windowController: windowController,
            presentedValue: presentedValue,
            sceneStorageValues: sceneStorageValues,
            sceneStorageKey: sceneStorageKey,
            closeObserver: closeObserver
        ))
        windowController.showWindow(nil)
    }

    private func windowWillClose(_ key: Int) {
        guard let index = entries.firstIndex(where: { $0.key == key }) else {
            return
        }
        let entry = entries.remove(at: index)
        NotificationCenter.default.removeObserver(entry.closeObserver)
        if let sceneStorageKey = entry.sceneStorageKey {
            sceneStorageStore.close(key: sceneStorageKey)
        }
        // -[NSWindow close] may still read the window after posting the notification.
        let windowController = entry.windowController
        DispatchQueue.main.async {
            withExtendedLifetime(windowController) {}
        }
    }
}

// MARK: - SceneList.Item + sizingOptions

extension SceneList.Item {
    /// The limits the content puts on the scene's windows.
    var sizingOptions: NSHostingSizingOptions {
        switch (resizability, value) {
        case (.contentSize, _), (.automatic, .settings):
            [.minSize, .maxSize]
        case (.contentMinSize, _), (.automatic, _):
            .minSize
        }
    }
}

// MARK: - WindowController

// FIXME
final class WindowController<Content>: NSWindowController where Content: View {
    init(_ hostingVC: NSHostingController<Content>, item: SceneList.Item) {
        self.hostingVC = hostingVC
        self.item = item
        super.init(window: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var windowNibName: NSNib.Name? { "" }

    let hostingVC: NSHostingController<Content>

    let item: SceneList.Item

    override func loadWindow() {
        window = NSWindow(contentViewController: hostingVC)
    }

    override func windowDidLoad() {
        super.windowDidLoad()
        sizeAndPlaceWindow()
    }

    private func sizeAndPlaceWindow() {
        guard let window else {
            return
        }
        let proposal = item.defaultSize.map { _ProposedSize($0) } ?? WindowSizeConstants.defaultProposedSize
        window.setContentSize(hostingVC.host.sizeThatFits(proposal))
        placeWindow(window)
    }

    private func placeWindow(_ window: NSWindow) {
        guard let visibleFrame = NSScreen.main?.visibleFrame else {
            return
        }
        let position = item.defaultPosition ?? .center
        let frame = window.frame
        window.setFrameOrigin(CGPoint(
            x: visibleFrame.minX + (visibleFrame.width - frame.width) * position.x,
            y: visibleFrame.maxY - frame.height - (visibleFrame.height - frame.height) * position.y
        ))
    }

    static func cascadedTopLeft(after previous: CGRect, size: CGSize, in visibleFrame: CGRect) -> CGPoint {
        let topLeft = CGPoint(x: previous.minX + 20, y: previous.maxY - 20)
        let frame = CGRect(origin: CGPoint(x: topLeft.x, y: topLeft.y - size.height), size: size)
        return visibleFrame.contains(frame) ? topLeft : CGPoint(x: visibleFrame.minX, y: visibleFrame.maxY)
    }
}

enum WindowSizeConstants {
    static let defaultProposedSize = _ProposedSize(width: 900, height: 450)
}

// MARK: - RootEnvironmentModifier [FIXME]

extension View {
    func rootEnvironment(
        sceneBridge: SceneBridge? = nil,
        sceneDelegateBox: AnyFallbackDelegateBox? = nil,
        sceneStorageValues: SceneStorageValues? = nil,
        scenePhase: ScenePhase = .background,
        sceneID: SceneID? = nil
    ) -> some View {
        modifier(RootEnvironmentModifier(
            sceneBridge: sceneBridge,
            sceneDelegateBox: sceneDelegateBox,
            sceneStorageValues: sceneStorageValues,
            scenePhase: scenePhase,
            sceneID: sceneID
        ))
    }
}

private struct RootEnvironmentModifier: PrimitiveViewModifier, _GraphInputsModifier {
    weak var sceneBridge: SceneBridge?
    weak var sceneDelegateBox: AnyFallbackDelegateBox?
    weak var sceneStorageValues: SceneStorageValues?
    var scenePhase: ScenePhase
    var sceneID: SceneID?

    static func _makeInputs(
        modifier: _GraphValue<Self>,
        inputs: inout _GraphInputs
    ) {
        inputs.environment = Attribute(
            Child(
                modifier: modifier.value,
                env: inputs.environment
            )
        )
    }

    struct Child: StatefulRule {
        @Attribute var modifier: RootEnvironmentModifier
        @Attribute var env: EnvironmentValues
        var oldModifier: RootEnvironmentModifier?

        typealias Value = EnvironmentValues

        mutating func updateValue() {
            let (modifier, modifierChanged) = $modifier.changedValue()
            let (environment, environmentChanged) = $env.changedValue()
            let shouldUpdate: Bool
            if environmentChanged {
                shouldUpdate = true
            } else if modifierChanged && oldModifier.map({ compareValues($0, modifier) }) != false {
                shouldUpdate = true
            } else if !hasValue {
                shouldUpdate = true
            } else {
                shouldUpdate = false
            }
            guard shouldUpdate else {
                return
            }
            var result = environment
            result[keyPath: SceneBridge.environmentStore] = modifier.sceneBridge
            result.sceneStorageValues = modifier.sceneStorageValues
            result.scenePhase = modifier.scenePhase
            result.sceneID = modifier.sceneID
            if modifier.scenePhase != .active {
                result.redactionReasons.formUnion(.privacy)
            }
            modifier.sceneDelegateBox?.addDelegate(to: &result)
            AppGraph.delegateBox?.addDelegate(to: &result)
            value = result
            oldModifier = modifier
        }
    }
}
#endif
