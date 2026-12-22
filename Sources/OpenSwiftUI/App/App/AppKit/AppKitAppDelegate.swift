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
    private var sceneListVersion: DisplayList.Version = .init()
    private var commandsListVersion: DisplayList.Version = .init()
    private var appDelegate: NSApplicationDelegate? = nil
//    private var menuBarExtrasController: AppMenuBarExtrasController = .init()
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
        // Before any window, so that each one is sized with the menu in place.
        if let settings = sceneList?.settingsItem {
            installSettingsMenu(showsSettings: !settings.options.contains(.commandsRemoved))
        }
        guard let item = sceneList?.primaryItem else {
            // An app with only a Settings scene launches without a window.
            if sceneList?.settingsItem == nil {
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

    private func installSettingsMenu(showsSettings: Bool) {
        let application = NSApplication.shared
        guard application.mainMenu == nil else {
            Log.runtimeIssues("The app has its own main menu, so no menu item opens its Settings scene")
            return
        }
        application.mainMenu = makeSettingsMainMenu(
            appName: currentAppName(),
            showsSettings: showsSettings,
            target: settingsMenuTarget,
            action: #selector(SettingsMenuTarget.showSettingsWindow(_:))
        )
    }

    // A menu item doesn't retain its target.
    private lazy var settingsMenuTarget = SettingsMenuTarget()

    private lazy var windowsController = AppWindowsController(graph: graph)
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
