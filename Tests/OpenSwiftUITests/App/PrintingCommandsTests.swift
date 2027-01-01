//
//  PrintingCommandsTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@_spi(Private) @testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .serialized)
struct PrintingCommandsTests {
    private struct PrintingApp: App {
        var body: some Scene {
            Settings { EmptyView() }
                .commands { PrintingCommands() }
        }
    }

    private struct TwoScenesApp: App {
        var body: some Scene {
            WindowGroup { EmptyView() }
                .commands { PrintingCommands() }
            Settings { EmptyView() }
                .commands { PrintingCommands() }
        }
    }

    private func fileMenu(_ app: some App) throws -> NSMenu {
        _ = NSApplication.shared
        let graph = AppGraph(app: app)
        graph.instantiate()
        let menus = AppKitCommandMenus(graph: graph, appName: "Fonts")
        menus.update()
        let mainMenu = NSMenu()
        menus.show(in: mainMenu)
        let menu = try #require(mainMenu.items.compactMap(\.submenu).first { $0.title == "File" })
        withExtendedLifetime(menus) {}
        return menu
    }

    // Darling's headers declare the mask as an integer, Apple's as the option set.
    private func modifiers(_ mask: NSEvent.ModifierFlags) -> NSEvent.ModifierFlags {
        mask
    }

    private func modifiers(_ mask: some BinaryInteger) -> NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: UInt(mask))
    }

    @Test
    func theFileMenuHasPageSetupAndPrint() throws {
        let menu = try fileMenu(PrintingApp())
        let items = Array(menu.items.suffix(2))
        #expect(items.map(\.title) == ["Page Setup\u{2026}", "Print\u{2026}"])
        #expect(items.map(\.action) == [Selector(("runPageLayout:")), Selector(("print:"))])
        #expect(items.map(\.keyEquivalent) == ["p", "p"])
        #expect(items.map { modifiers($0.keyEquivalentModifierMask) } == [[.command, .shift], .command])
        #expect(items.allSatisfy { $0.target == nil })
    }

    @Test
    func twoScenesWithPrintingCommandsGiveOnePrintItem() throws {
        let menu = try fileMenu(TwoScenesApp())
        #expect(menu.items.filter { $0.title == "Print\u{2026}" }.count == 1)
    }
}
#endif
