//
//  AppKitAppDelegate.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: CD9513E1DBF2FF41775224EE6D5A7974 (SwiftUI)

#if os(macOS)
import Foundation
import AppKit
import OpenSwiftUICore

class AppDelegate: NSResponder, NSApplicationDelegate {
    var graph: AppGraph
    private var sceneVersions: [DisplayList.Version] = []
    private var commandsListVersion: DisplayList.Version = .init()
    private var appDelegate: NSApplicationDelegate? = nil
//    private var dialogController: AppModalDialogsController = .init()
//    private var badgeSeed: VersionSeedTracker<BadgePreferenceKey> = .init(.invalid)
    var isFinishedLaunching: Bool = false
    private var primarySceneIsWindow = false
    var shouldPresentInitialWindowOnLauncher: Bool = true

    init(appGraph: AppGraph) {
        graph = appGraph
        // windowsController
        // SceneNavigationStrategy_Mac.shared
        let delegate: NSApplicationDelegate?
        if let box = AppGraph.delegateBox,
           let appDelegate = box.delegate as? NSApplicationDelegate {
            delegate = appDelegate
        } else {
            delegate = nil
        }
        appDelegate = delegate
        NSMenu._setAlwaysCallDelegateBeforeSidebandUpdaters(true)
        NSMenu._setAlwaysInstallWindowTabItems(true)
        NSDocumentController._setUsingModernDocuments(true)
        super.init()
    }

    required init?(coder: NSCoder) {
        preconditionFailure("Decoding not supported")
    }

    override func responds(to aSelector: Selector!) -> Bool {
        // Answering at all changes what AppKit does after the last window closes.
        if aSelector == #selector(NSApplicationDelegate.applicationShouldTerminateAfterLastWindowClosed(_:)) {
            return primarySceneIsWindow || appDelegate?.responds(to: aSelector) ?? false
        }
        let canDelegateRespond = appDelegate?.responds(to: aSelector) ?? false
        let canSelfRespond = AppDelegate.instancesRespond(to: aSelector)
        return canDelegateRespond || canSelfRespond
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        appDelegate
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        Update.begin()
        defer { Update.end() }
        AppWindowsController.shared = windowsController
        // FIXME
        let sceneList = graph.rootSceneList
        graph.addObserver(self)
        // Before any window, so that each one is sized with the menu in place.
        updateMainMenu()
        menuBarExtras.update()
        guard let item = sceneList?.primaryItem else {
            // An app with only a Settings scene or menu bar extras launches without a window.
            if sceneList?.items.isEmpty ?? true {
                Log.runtimeIssues("The app declares no scene to show")
            }
            return
        }
        if case .singleWindow = item.value {
            primarySceneIsWindow = true
        }
        windowsController.present(item)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        appDelegate?.applicationShouldTerminateAfterLastWindowClosed?(sender) ?? primarySceneIsWindow
    }

    /// Installs the main menu once there is something for it, and brings its
    /// command menus up to date.
    private func updateMainMenu() {
        commandMenus.update()
        let settings = graph.rootSceneList?.settingsItem
        if mainMenu == nil, settings != nil || !commandMenus.menus.isEmpty {
            let application = NSApplication.shared
            guard application.mainMenu == nil else {
                Log.runtimeIssues("The app has its own main menu, so its commands and Settings scene aren't in it")
                return
            }
            let menu = makeMainMenu(
                appName: currentAppName(),
                showsSettings: settings.map { !$0.options.contains(.commandsRemoved) } ?? false,
                target: settingsMenuTarget,
                action: #selector(SettingsMenuTarget.showSettingsWindow(_:))
            )
            application.mainMenu = menu
            mainMenu = menu
        }
        if let mainMenu {
            commandMenus.show(in: mainMenu)
        }
    }

    // A menu item doesn't retain its target.
    private lazy var settingsMenuTarget = SettingsMenuTarget()

    private lazy var windowsController = AppWindowsController(graph: graph)

    private var mainMenu: NSMenu?

    private lazy var commandMenus = AppKitCommandMenus(graph: graph)

    private lazy var menuBarExtras = AppKitMenuBarExtras(graph: graph)
}

// MARK: - AppDelegate + AppGraphObserver

extension AppDelegate: AppGraphObserver {
    // The windows don't follow later changes of the scenes yet.
    func scenesDidChange(phaseChanged: Bool) {
        let versions = graph.rootSceneList?.items.map(\.version) ?? []
        guard versions != sceneVersions else {
            return
        }
        sceneVersions = versions
        // Not now, see commandsDidChange().
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                self?.menuBarExtras.update()
            }
        }
    }

    func commandsDidChange() {
        // Arrives during the app graph's update, where building the menus' view
        // graphs is re-entrant.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                Update.ensure {
                    self?.updateMainMenu()
                }
            }
        }
    }
}

// MARK: - App Utils

func currentAppName() -> String {
    if let name = Bundle.main.localizedValue(for: "CFBundleDisplayName") {
        return name
    } else if let name = Bundle.main.localizedValue(for: "CFBundleName") {
        return name
    } else {
        return ProcessInfo.processInfo.processName
    }
}

extension Bundle {
    fileprivate func localizedValue(for key: String) -> String? {
        if let localizedInfoDictionary,
           let value = localizedInfoDictionary[key] as? String {
            return value
        } else if let infoDictionary,
                  let value = infoDictionary[key] as? String {
            return value
        } else {
            return nil
        }
    }
}

#endif
