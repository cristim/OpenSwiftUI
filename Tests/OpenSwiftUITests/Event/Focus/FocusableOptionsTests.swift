//
//  FocusableOptionsTests.swift
//  OpenSwiftUITests

@_spi(Private)
import OpenSwiftUI
import Testing

struct FocusableOptionsTests {
    @Test
    @available(OpenSwiftUI_v5_0, *)
    func allHasTheMeasuredBits() {
        #expect(FocusableOptions.all.rawValue == 7)
        #expect(FocusableOptions.all.isSuperset(of: [.fromMouse, .platformItemDrawsFocusRingMask]))
    }
}
