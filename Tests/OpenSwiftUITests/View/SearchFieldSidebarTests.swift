//
//  SearchFieldSidebarTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SearchFieldSidebarTests {
    @Test
    func sidebarIsShownLikeAutomatic() {
        #expect(SearchFieldPlacement.sidebar.role == SearchFieldPlacement.automatic.role)
    }
}
