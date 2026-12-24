//
//  StepperTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
private func stepper(in view: NSView) -> NSStepper? {
    (view as? NSStepper) ?? view.subviews.lazy.compactMap { stepper(in: $0) }.first
}

@MainActor
private final class Model<V: Strideable> {
    var value: V
    let bounds: ClosedRange<V>
    var editing: [Bool] = []

    init(_ value: V, in bounds: ClosedRange<V>) {
        self.value = value
        self.bounds = bounds
    }

    /// The control of a hosting view made for the current value.
    func show(step: V.Stride = 1) throws -> StepperFixture {
        let host = NSHostingView(rootView: Stepper(
            "Count",
            value: Binding(get: { self.value }, set: { self.value = $0 }),
            in: bounds,
            step: step,
            onEditingChanged: { self.editing.append($0) }
        ))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 40)
        host.layoutSubtreeIfNeeded()
        return StepperFixture(host: host, control: try #require(stepper(in: host)))
    }

    func click(up: Bool, step: V.Stride = 1) throws {
        try show(step: step).click(up: up)
    }
}

@MainActor
private struct StepperFixture {
    /// Keeps the control's target alive.
    let host: NSView
    let control: NSStepper

    /// A click on one half of the control; a disabled half does nothing.
    func click(up: Bool) {
        let changed = up ? control.maxValue : control.minValue
        guard changed != 0 else { return }
        control.doubleValue = changed
        control.sendAction(control.action, to: control.target)
    }
}

@MainActor
@Suite(.tags(.aigc))
struct StepperTests {
    @Test
    func aClickChangesTheValueByTheStep() throws {
        let model = Model(4, in: 0 ... 10)
        try model.click(up: true)
        #expect(model.value == 5)
        try model.click(up: false, step: 3)
        #expect(model.value == 2)
        #expect(model.editing == [true, false, true, false])
    }

    @Test
    func theValueStaysInTheRange() throws {
        let model = Model(9, in: 0 ... 10)
        try model.click(up: true, step: 5)
        #expect(model.value == 10)
        // Nothing is left in this direction, so the control offers none.
        try model.click(up: true)
        #expect(model.value == 10)
        #expect(model.editing == [true, false])
        try model.click(up: false, step: 20)
        #expect(model.value == 0)
    }

    @Test
    func showingAValueAtTheEndOfItsTypeDoesNotOverflow() throws {
        let zero = Model(UInt(0), in: 0 ... 10)
        let atZero = try zero.show()
        #expect(atZero.control.minValue == 0)
        atZero.click(up: true)
        #expect(zero.value == 1)

        let full = Model(UInt8(255), in: 0 ... 255)
        let atFull = try full.show()
        #expect(atFull.control.maxValue == 0)
        atFull.click(up: false)
        #expect(full.value == 254)

        let small = Model(UInt(3), in: 0 ... 10)
        try small.click(up: false, step: 5)
        #expect(small.value == 0)
    }

    @Test
    func aRangeWiderThanTheStepTypeCanBeStepped() throws {
        let unsigned = Model(UInt(0), in: 0 ... UInt.max)
        try unsigned.click(up: true)
        #expect(unsigned.value == 1)
        let signed = Model(Int.max, in: Int.min ... Int.max)
        try signed.click(up: false)
        #expect(signed.value == Int.max - 1)
    }

    @Test
    func aClickStartsFromTheValueAtThatTime() throws {
        let model = Model(4, in: 0 ... 10)
        let fixture = try model.show()
        fixture.click(up: true)
        fixture.click(up: true)
        #expect(model.value == 6)
        model.value = 8
        fixture.click(up: true)
        #expect(model.value == 9)
        model.value = 10
        fixture.click(up: true)
        #expect(model.value == 10)
    }

    @Test
    func aValueOutsideTheRangeOnlyMovesTowardsIt() throws {
        let above = Model(20, in: 0 ... 10)
        let fromAbove = try above.show()
        #expect(fromAbove.control.maxValue == 0)
        fromAbove.click(up: false)
        #expect(above.value == 10)

        let below = Model(-5, in: 0 ... 10)
        let fromBelow = try below.show()
        #expect(fromBelow.control.minValue == 0)
        fromBelow.click(up: true)
        #expect(below.value == 0)
    }
}
#endif
