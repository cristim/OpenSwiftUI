//
//  HelpButtonTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import Testing

@MainActor
struct HelpButtonTests {
    @Test
    func actionOpensTheAnchorInTheBook() {
        var opened: [String] = []
        let button = PlatformHelpButton(anchor: "anchor", book: "book") { anchor, book in
            opened = [anchor, book]
        }
        button.makeCoordinator().openHelp(nil)
        #expect(opened == ["anchor", "book"])
    }
}
#endif
