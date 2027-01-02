//
//  PrintingCommands.swift
//  OpenSwiftUI
//
//  Status: WIP

#if os(macOS)
import AppKit
#endif
import OpenSwiftUICore

// MARK: - PrintingCommands

/// The commands that print the app's content, in the File menu.
///
/// The items send `runPageLayout:` and `print:` up the responder chain. Print is
/// disabled when nothing there answers; on Darling the application always
/// answers Page Setup.
// Apple's documentation does not list the type, hence SPI.
// GUESS: the versions are those of SidebarCommands.
@_spi(Private)
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct PrintingCommands: Commands {
    nonisolated public init() {
        _openSwiftUIEmptyStub()
    }

    public var body: some Commands {
        #if os(macOS)
        CommandGroup(initializing: .printItem) {
            StandardMenuItem(
                title: "Page Setup\u{2026}",
                shortcut: KeyboardShortcut("p", modifiers: [.command, .shift]),
                action: .send(Selector(("runPageLayout:")))
            )
            // GUESS: `print:`. The first responder answers it: a focused view
            // prints itself alone, the window itself prints all of it. A
            // document may expect `printDocument:`.
            StandardMenuItem(
                title: "Print\u{2026}",
                shortcut: KeyboardShortcut("p"),
                action: .send(Selector(("print:")))
            )
        }
        #else
        EmptyCommands()
        #endif
    }
}

@_spi(Private)
@available(*, unavailable)
extension PrintingCommands: Sendable {}
