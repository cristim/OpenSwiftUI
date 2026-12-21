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
        let closeObserver: any NSObjectProtocol
    }

    private let graph: AppGraph
    private var entries: [Entry] = []
    private var nextKey = 0
    private var cascadePoint: NSPoint = .zero

    init(graph: AppGraph) {
        self.graph = graph
    }

    static func open(id: String) {
        afterUpdate { controller in
            guard let item = controller.graph.rootSceneList?.windowGroup(id: id) else {
                Log.runtimeIssues("No window group matches openWindow(id: %@)", [id])
                return
            }
            controller.present(item)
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

    /// Shows a new window for a scene. The caller holds the update lock.
    func present(_ item: SceneList.Item, value: AnyHashable? = nil) {
        let presentedValue = PresentedWindowValue(value)
        let rootView = item.value.view
            .frame(width: 500, height: 300)
            .environment(\.presentedWindowValue, presentedValue)
            .rootEnvironment(sceneID: item.id)
        let hostingController = NSHostingController(rootView: rootView)
        /* OpenSwiftUI Addition Begin */
        if let rendererConfiguration = graph.rendererConfiguration {
            hostingController._rendererConfiguration = rendererConfiguration
        }
        /* OpenSwiftUI Addition End */
        hostingController.host.inheritedEnvironment = item.environment
        let windowController = WindowController(hostingController)
        guard let window = windowController.window else {
            preconditionFailure("loadWindow() made no window")
        }
        // The window controller owns the window.
        window.isReleasedWhenClosed = false
        cascadePoint = window.cascadeTopLeft(from: cascadePoint)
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
        // -[NSWindow close] may still read the window after posting the notification.
        let windowController = entry.windowController
        DispatchQueue.main.async {
            withExtendedLifetime(windowController) {}
        }
    }
}

// MARK: - WindowController

// FIXME
final class WindowController<Content>: NSWindowController where Content: View {
    init(_ hostingVC: NSHostingController<Content>) {
        self.hostingVC = hostingVC
        super.init(window: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var windowNibName: NSNib.Name? { "" }

    let hostingVC: NSHostingController<Content>

    override func loadWindow() {
        window = NSWindow(contentViewController: hostingVC)
        window?.center()
    }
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
