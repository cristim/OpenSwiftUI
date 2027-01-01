//
//  SettingsLaunchTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

// The runtime issues of the launch aren't checked: they are only observable in
// builds with OPENSWIFTUI_LINK_TESTING, which no test relies on.
extension AppWindowsControllerSuites {
    @MainActor
    @Suite(.serialized, .tags(.aigc))
    struct SettingsLaunchTests {}
}

extension AppWindowsControllerSuites.SettingsLaunchTests {
    private struct SettingsApp: App {
        var body: some Scene {
            Settings { EmptyView() }
        }
    }

    private struct RemovedCommandsApp: App {
        var body: some Scene {
            Settings { EmptyView() }
                .commandsRemoved()
        }
    }

    private struct CommandApp: App {
        static var showsTools: Binding<Bool>?

        @State private var showsTools = true

        var body: some Scene {
            CommandApp.showsTools = $showsTools
            return Settings { EmptyView() }
                .commands {
                    if showsTools {
                        CommandMenu("Tools") { Button("Fire") {} }
                    }
                    CommandMenu("Debug") { EmptyView() }
                }
        }
    }

    private struct PlainApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
        }
    }

    private final class RejectingDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
        func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
            false
        }
    }

    private func launch(_ app: some App) -> AppDelegate {
        let graph = AppGraph(app: app)
        graph.instantiate()
        return launch(graph)
    }

    private func launch(_ graph: AppGraph) -> AppDelegate {
        let delegate = AppDelegate(appGraph: graph)
        delegate.applicationWillFinishLaunching(
            Notification(name: NSApplication.willFinishLaunchingNotification)
        )
        return delegate
    }

    private func settingsItem() throws -> NSMenuItem {
        let appMenu = try #require(NSApplication.shared.mainMenu?.items.first?.submenu)
        return try #require(appMenu.items.first { $0.title == "Settings\u{2026}" })
    }

    @Test
    func launchInstallsAMenuOnlyWhenTheAppHasNone() throws {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        defer { application.mainMenu = previousMenu }

        let ownMenu = NSMenu(title: "Own")
        application.mainMenu = ownMenu
        _ = launch(SettingsApp())
        #expect(application.mainMenu === ownMenu)

        application.mainMenu = nil
        _ = launch(SettingsApp())
        _ = try settingsItem()
    }

    @Test
    func launchLeavesOutTheItemOfRemovedCommands() throws {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        defer { application.mainMenu = previousMenu }
        application.mainMenu = nil
        _ = launch(RemovedCommandsApp())
        let appMenu = try #require(application.mainMenu?.items.first?.submenu)
        #expect(appMenu.items.compactMap(\.action) == [
            #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            #selector(NSApplication.hide(_:)),
            #selector(NSApplication.terminate(_:)),
        ])
    }

    @Test
    func userDelegateDoesNotValidateTheSettingsItem() throws {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        let previousBox = AppGraph.delegateBox
        defer {
            application.mainMenu = previousMenu
            AppGraph.delegateBox = previousBox
        }
        application.mainMenu = nil
        AppGraph.delegateBox = FallbackDelegateBox<RejectingDelegate>(nil)
        let delegate = launch(SettingsApp())
        let item = try settingsItem()
        item.menu?.update()
        #expect(item.isEnabled)
        withExtendedLifetime(delegate) {}
    }

    // Blocks already queued on the main queue run before this returns.
    private func drainMainQueue() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.async { continuation.resume() }
        }
    }

    @Test
    func launchLeavesTheUsersMenuWithoutTheCommandMenus() {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        defer { application.mainMenu = previousMenu }
        let ownMenu = NSMenu(title: "Own")
        application.mainMenu = ownMenu
        _ = launch(CommandApp())
        #expect(application.mainMenu === ownMenu)
        #expect(ownMenu.numberOfItems == 0)
    }

    @Test
    func launchInstallsAMenuWithoutCommandsOrSettings() async {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        defer { application.mainMenu = previousMenu }
        application.mainMenu = nil
        let existing = Set(application.windows.map(ObjectIdentifier.init))
        let delegate = launch(PlainApp())
        // Before the suspension, during which other tests open windows.
        let opened = application.windows.filter { !existing.contains(ObjectIdentifier($0)) }
        await drainMainQueue()
        #expect(application.mainMenu?.items.dropFirst().map(\.title) == ["File", "Edit", "Window", "Help"])
        opened.forEach { $0.close() }
        withExtendedLifetime(delegate) {}
    }

    @Test
    func aCommandMenuRemovedByStateLeavesTheMainMenu() async throws {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        defer { application.mainMenu = previousMenu }
        application.mainMenu = nil
        let graph = AppGraph(app: CommandApp())
        graph.instantiate()
        let delegate = launch(graph)
        let mainMenu = try #require(application.mainMenu)
        #expect(mainMenu.items.dropFirst().map(\.title) == ["File", "Edit", "Tools", "Debug", "Window", "Help"])
        try #require(CommandApp.showsTools).wrappedValue = false
        Update.ensure { graph.flushTransactions() }
        await drainMainQueue()
        #expect(mainMenu.items.dropFirst().map(\.title) == ["File", "Edit", "Debug", "Window", "Help"])
        withExtendedLifetime(delegate) {}
    }

    @Test
    func choosingSettingsTwiceMakesOneWindow() async throws {
        let application = NSApplication.shared
        let previousMenu = application.mainMenu
        defer { application.mainMenu = previousMenu }
        application.mainMenu = nil
        let delegate = launch(SettingsApp())
        let item = try settingsItem()
        let action = try #require(item.action)
        let existing = Set(application.windows.map(ObjectIdentifier.init))
        application.sendAction(action, to: item.target, from: item)
        application.sendAction(action, to: item.target, from: item)
        // The windows are shown by blocks queued ahead of this one.
        await drainMainQueue()
        let opened = application.windows.filter {
            !existing.contains(ObjectIdentifier($0)) && $0.title.hasSuffix(" Settings")
        }
        #expect(opened.count == 1)
        opened.forEach { $0.close() }
        withExtendedLifetime(delegate) {}
    }
}
#endif
