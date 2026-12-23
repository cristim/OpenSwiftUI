//
//  PrintingHostingViewTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
struct PrintingHostingViewTests {
    @Test
    func initializesAsHostingViewSubclass() {
        let host: NSHostingView<EmptyView> = PrintingHostingView(rootView: EmptyView())
        #expect(ObjectIdentifier(type(of: host)) == ObjectIdentifier(PrintingHostingView<EmptyView>.self))
    }
}
#endif
