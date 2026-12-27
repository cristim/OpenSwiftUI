// Copyright (C) 2026 Darling contributors

@testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ScrollIndicatorVisibilityTests {
    @Test
    func valuesAreDistinct() {
        let values: [ScrollIndicatorVisibility] = [.automatic, .visible, .hidden, .never]
        for (index, value) in values.enumerated() {
            #expect(values.firstIndex(of: value) == index)
        }
    }

    // What the scroll view does by itself, and whether scrollers are shown all the time, then the
    // result for each value. Read on macOS 26.7.3 from the NSScrollView of a ScrollView.
    private static let scrollers: [(Bool, Bool, [Bool])] = [
        (true, true, [true, true, true, false]),
        (false, true, [false, true, true, false]),
        (true, false, [true, true, false, false]),
        (false, false, [false, true, false, false]),
    ]

    @Test(arguments: scrollers)
    func scrollerForEachValue(automatic: Bool, isPersistent: Bool, expected: [Bool]) {
        let values: [ScrollIndicatorVisibility] = [.automatic, .visible, .hidden, .never]
        let result = values.map { $0.role.hasScroller(automatic: automatic, isPersistent: isPersistent) }
        #expect(result == expected)
    }

    @Test
    func environmentDefaultsToAutomatic() {
        let roles = EnvironmentValues().scrollIndicatorRoles
        #expect(roles.horizontal == .automatic)
        #expect(roles.vertical == .automatic)
    }
}
