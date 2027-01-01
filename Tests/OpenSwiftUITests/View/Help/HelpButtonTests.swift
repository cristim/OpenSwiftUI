//
//  HelpButtonTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
@testable import OpenSwiftUI
import Testing

@MainActor
struct HelpButtonTests {
    @Test
    func actionOpensTheAnchorInTheBook() {
        var opened: [String] = []
        let button = PlatformHelpButton(anchor: "anchor", book: "book") { anchor, book in
            opened = [anchor, book ?? ""]
        }
        button.makeCoordinator().openHelp(nil)
        #expect(opened == ["anchor", "book"])
    }

    @Test(arguments: ["Example Help", nil])
    func helpLinkOpensTheAnchorInTheBundlesBook(name: String?) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let info: NSDictionary = name.map { ["CFBundleHelpBookName": $0] } ?? [:]
        #expect(info.write(to: directory.appendingPathComponent("Info.plist"), atomically: true))
        var button = HelpLink.anchorButton("anchor", bundle: try #require(Bundle(url: directory)))
        var opened: [String?] = []
        button.open = { opened = [$0, $1] }
        button.makeCoordinator().openHelp(nil)
        #expect(opened == ["anchor", name])
    }
}
#endif
