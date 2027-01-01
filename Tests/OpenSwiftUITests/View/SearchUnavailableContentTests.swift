//
//  SearchUnavailableContentTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SearchUnavailableContentTests {
    @Test
    func theTitleNamesWhatWasSearched() {
        #expect(SearchUnavailableContent.Label(text: nil).title == "Nothing found")
        #expect(SearchUnavailableContent.Label(text: "").title == "Nothing found")
        #expect(SearchUnavailableContent.Label(text: "serif").title == "Nothing found for “serif”")
    }
}
