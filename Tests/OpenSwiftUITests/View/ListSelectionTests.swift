//
//  ListSelectionTests.swift
//  OpenSwiftUITests

@testable import OpenSwiftUI
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ListSelectionTests {
    @Test
    func normalAndCommandClicksUpdateSelection() {
        let rows = [1, 2, 3]
        let replacement = ListSelectionUpdate.apply(1, rows: rows, selection: [2, 3], anchor: 3, extending: false, toggling: false)
        let addition = ListSelectionUpdate.apply(3, rows: rows, selection: replacement.selection, anchor: replacement.anchor, extending: false, toggling: true)
        let removal = ListSelectionUpdate.apply(1, rows: rows, selection: addition.selection, anchor: addition.anchor, extending: false, toggling: true)
        #expect(replacement.selection == [1])
        #expect(addition.selection == [1, 3])
        #expect(removal.selection == [3])
        #expect(removal.anchor == 1)
    }

    @Test
    func shiftSelectsTheVisibleRangeInEitherDirection() {
        let rows = [9, 2, 7, 3, 5]
        let forward = ListSelectionUpdate.apply(3, rows: rows, selection: [9], anchor: 2, extending: true, toggling: false)
        let backward = ListSelectionUpdate.apply(2, rows: rows, selection: [9], anchor: 3, extending: true, toggling: false)
        let additive = ListSelectionUpdate.apply(2, rows: rows, selection: [9], anchor: 3, extending: true, toggling: true)
        #expect(forward.selection == [2, 7, 3])
        #expect(forward.anchor == 2)
        #expect(backward.selection == [2, 7, 3])
        #expect(backward.anchor == 3)
        #expect(additive.selection == [9, 2, 7, 3])
    }

    @Test
    func shiftRestartsWhenTheAnchorRowWasRemoved() {
        let result = ListSelectionUpdate.apply(3, rows: [1, 3], selection: [2], anchor: 2, extending: true, toggling: false)
        #expect(result.selection == [3])
        #expect(result.anchor == 3)
    }

    @Test
    func optionalSelectionIgnoresShiftAndCommandClickClearsIt() {
        var selected: Int?
        let selection = ListSelection.optional(Binding(get: { selected }, set: { selected = $0 }))
        _ = selection.click(1, rows: [1, 2, 3], anchor: nil, extending: false, toggling: false)
        #expect(selected == 1 && selection.contains(1))
        _ = selection.click(3, rows: [1, 2, 3], anchor: 1, extending: true, toggling: false)
        #expect(selected == 3 && !selection.contains(1) && !selection.contains(2))
        _ = selection.click(2, rows: [1, 2, 3], anchor: 3, extending: false, toggling: true)
        #expect(selected == 2)
        _ = selection.click(2, rows: [1, 2, 3], anchor: 2, extending: false, toggling: true)
        #expect(selected == nil)
    }

    @Test
    func requiredSelectionKeepsAValueOnShiftAndCommandClick() {
        var selected = 1
        let selection = ListSelection.required(Binding(get: { selected }, set: { selected = $0 }))
        _ = selection.click(3, rows: [1, 2, 3], anchor: 1, extending: true, toggling: false)
        #expect(selected == 3 && !selection.contains(2))
        _ = selection.click(2, rows: [1, 2, 3], anchor: 3, extending: false, toggling: true)
        #expect(selected == 2)
        _ = selection.click(2, rows: [1, 2, 3], anchor: 2, extending: false, toggling: true)
        #expect(selected == 2)
    }
}
