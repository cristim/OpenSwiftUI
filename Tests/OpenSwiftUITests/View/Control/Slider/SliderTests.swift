//
//  SliderTests.swift
//  OpenSwiftUITests

import Foundation
@_spi(Private)
@testable import OpenSwiftUI
import Testing

struct SliderTests {
    @Test
    func example() {
        let s = Slider(value: .constant(233), in: 200.0 ... 300.0, step: 28.0)
        #expect(abs(s.skipDistance - 0.333) <= 0.001)
        #expect(s.discreteValueCount == 4)
    }
}

#if os(macOS)
@MainActor
struct SliderMarkTests {
    @Test
    func marksArePlacedAtTheirValues() {
        let slider = Slider(value: .constant(12), in: 10 ... 18) {
            EmptyView()
        } marks: {
            SliderMark(10)
            SliderMark(12)
            SliderMark(18)
        }
        #expect(slider.marks.map { sliderMarkPosition($0.value, width: 121) } == [10.5, 35.5, 110.5])
    }

    // A style draws the slider of its configuration, not the app's.
    @Test
    func theStyleConfigurationKeepsTheMarks() {
        let slider = Slider(value: .constant(0.5)) {
            EmptyView()
        } marks: {
            SliderMark(0.25)
        }
        let configuration = Slider<SliderStyleLabel, SliderStyleValueLabel>(slider)
        #expect(configuration.marks.map(\.value) == [0.25])
    }

    @Test
    func marksOutsideTheBoundsAreDropped() {
        let slider = Slider(value: .constant(0.5)) {
            EmptyView()
        } marks: {
            SliderMark(-0.5)
            SliderMark(0.5)
            SliderMark(1.5)
        }
        #expect(slider.marks.map(\.value) == [0.5])
    }
}
#endif
