//
//  ControlSizingBehaviorTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
@testable import OpenSwiftUI
import Testing

@MainActor
struct ControlSizingBehaviorTests {
    @Test
    func layoutDoesNotChange() {
        let view = Color.red.frame(width: 30, height: 20)
        #expect(size(of: view._controlSizingBehavior(.flexible)) == size(of: view))
    }

    private func size(of view: some View) -> CGSize {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 100, height: 100))
    }
}
#endif
