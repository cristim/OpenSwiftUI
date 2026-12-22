//
//  AppKitSettingsMenu.swift
//  OpenSwiftUI
//
//  Status: WIP

#if os(macOS)
import AppKit

// MARK: - SettingsMenuTarget

/// The target of the Settings menu item. The app delegate can't be it: it
/// forwards to the user's delegate, whose menu validation would then decide
/// whether the item is enabled.
@preconcurrency
@MainActor
final class SettingsMenuTarget: NSObject {
    @objc
    func showSettingsWindow(_ sender: Any?) {
        AppWindowsController.openSettings()
    }
}

// MARK: - makeSettingsMainMenu

/// The main menu of an app with a Settings scene: an app menu with an item that
/// opens the settings window, unless the scene's commands are removed, and one
/// that quits.
@preconcurrency
@MainActor
func makeSettingsMainMenu(
    appName: String,
    showsSettings: Bool,
    target: AnyObject,
    action: Selector
) -> NSMenu {
    let appMenu = NSMenu(title: appName)
    if showsSettings {
        appMenu.addItem(withTitle: "Settings\u{2026}", action: action, keyEquivalent: ",").target = target
        appMenu.addItem(.separator())
    }
    appMenu.addItem(
        withTitle: "Quit \(appName)",
        action: #selector(NSApplication.terminate(_:)),
        keyEquivalent: "q"
    )
    let mainMenu = NSMenu()
    mainMenu.addItem(withTitle: appName, action: nil, keyEquivalent: "").submenu = appMenu
    return mainMenu
}
#endif
