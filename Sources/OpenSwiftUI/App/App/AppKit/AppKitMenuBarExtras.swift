// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
import Dispatch
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
import OpenSwiftUICore

// MARK: - AppKitMenuBarExtras

/// The status items of the app's MenuBarExtra scenes.
@preconcurrency
@MainActor
final class AppKitMenuBarExtras {
    private let graph: AppGraph
    private var extras: [AppKitMenuBarExtra] = []

    init(graph: AppGraph) {
        self.graph = graph
    }

    /// Reads the app's scenes again. An extra that stays keeps its status item
    /// and the state of its content.
    func update() {
        let items = Update.ensure {
            // A change of the app's state may not have reached the scenes yet.
            graph.flushTransactions()
            return graph.rootSceneList?.items ?? []
        }
        let previous = extras
        extras = items.compactMap { item in
            guard case let .menuBarExtra(configuration) = item.value, configuration.isInserted else {
                return nil
            }
            let extra = previous.first { $0.id == item.id } ?? AppKitMenuBarExtra(id: item.id) { [weak self] in
                self?.update()
            }
            extra.show(configuration, environment: item.environment)
            return extra
        }
        let removed = previous.filter { old in !extras.contains { $0 === old } }
        removed.forEach { $0.remove() }
        // This may run inside a callback of a removed menu.
        DispatchQueue.main.async {
            withExtendedLifetime(removed) {}
        }
    }
}

// MARK: - AppKitMenuBarExtra

@preconcurrency
@MainActor
private final class AppKitMenuBarExtra {
    let id: SceneID
    private let statusItem = systemStatusBar.statusItem(withLength: variableStatusItemLength)
    private let menu: AppKitEntriesMenu
    private let labelHost = NSHostingView(rootView: AnyView(EmptyView()))
    private var insertion: Binding<Bool>?
    private var visibility: NSKeyValueObservation?

    init(id: SceneID, menuWillOpen: @escaping @MainActor () -> Void) {
        self.id = id
        menu = AppKitEntriesMenu { _ in menuWillOpen() }
        labelHost.viewGraph.addPreference(StatusLabelKey.self)
        statusItem.menu = menu.menu
        statusItem.behavior = .removalAllowed
        // AppKit keeps an item hidden that the user removed in an earlier run, but the scene says that it is inserted.
        statusItem.isVisible = true
        visibility = statusItem.observe(\.isVisible) { [weak self] item, _ in
            MainActor.assumeIsolated {
                if !item.isVisible {
                    self?.insertion?.wrappedValue = false
                }
            }
        }
    }

    func show(_ configuration: MenuBarExtraConfiguration, environment: EnvironmentValues) {
        insertion = configuration.insertion
        menu.reader.setContent(configuration.content, environment: environment)
        labelHost.inheritedEnvironment = environment
        labelHost.rootView = AnyView(Color.clear.modifier(StatusLabelReader(label: configuration.label)))
        let label = Update.ensure {
            labelHost.viewGraph.flushTransactions()
            labelHost.updateGraph()
            return labelHost.viewGraph.preferenceValue(StatusLabelKey.self)
        }
        if label.title.isEmpty, label.image == nil {
            Log.runtimeIssues("The label of a MenuBarExtra has neither a text nor an image to show")
        }
        guard let button = statusItem.labelButton else {
            return
        }
        button.title = label.title
        button.image = label.image
        button.imagePosition = label.image == nil ? .noImage : .imageLeft
    }

    func remove() {
        visibility = nil
        menu.detach()
        systemStatusBar.removeStatusItem(statusItem)
    }
}

// Darling declares the status bar and the button as methods and the length as an untyped macro.
#if OPENSWIFTUI_DARLING
@MainActor
private var systemStatusBar: NSStatusBar { NSStatusBar.system() }
private let variableStatusItemLength = CGFloat(NSVariableStatusItemLength)

extension NSStatusItem {
    fileprivate var labelButton: NSStatusBarButton? { button() }
}
#else
@MainActor
private var systemStatusBar: NSStatusBar { NSStatusBar.system }
private let variableStatusItemLength = NSStatusItem.variableLength

extension NSStatusItem {
    @MainActor
    fileprivate var labelButton: NSStatusBarButton? { button }
}
#endif

// MARK: - Label

/// What a status item can show of a label.
private struct StatusLabel {
    var title = ""
    var image: NSImage?
}

private struct StatusLabelKey: HostPreferenceKey {
    static var defaultValue: StatusLabel { StatusLabel() }

    static func reduce(value: inout StatusLabel, nextValue: () -> StatusLabel) {
        value = nextValue()
    }
}

private struct StatusLabelReader: MultiViewModifier, PrimitiveViewModifier {
    var label: AnyView

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        var outputs = body(_Graph(), inputs)
        let list = Attribute(PlatformItemListGenerator(
            flags: LabelPlatformItemListFlags.self,
            content: modifier.value[offset: { .of(&$0.label) }],
            inputs: inputs,
            inputsIncludeGeometry: true
        ))
        outputs.preferences.makePreferenceWriter(
            inputs: inputs.preferences,
            key: StatusLabelKey.self,
            value: Attribute(FirstItems(list: list))
        )
        return outputs
    }

    private struct FirstItems: Rule {
        @Attribute var list: PlatformItemList

        var value: StatusLabel {
            StatusLabel(
                title: list.items.lazy.compactMap { $0.text?.string }.first ?? "",
                image: list.items.lazy.compactMap { $0.resolvedImage?.basePlatformItemImage as? NSImage }.first
            )
        }
    }
}
#endif
