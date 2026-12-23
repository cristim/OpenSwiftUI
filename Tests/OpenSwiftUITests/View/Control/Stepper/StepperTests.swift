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
private final class Model {
    var value: Int
    var editing: [Bool] = []

    init(_ value: Int) { self.value = value }

    /// A click on one half of the control, seen by a hosting view made for the current value.
    func click(up: Bool, step: Int = 1) throws {
        let host = NSHostingView(rootView: Stepper(
            "Count",
            value: Binding(get: { self.value }, set: { self.value = $0 }),
            in: 0 ... 10,
            step: step,
            onEditingChanged: { self.editing.append($0) }
        ))
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 40)
        host.layoutSubtreeIfNeeded()
        let control = try #require(stepper(in: host))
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
        let model = Model(4)
        try model.click(up: true)
        #expect(model.value == 5)
        try model.click(up: false, step: 3)
        #expect(model.value == 2)
        #expect(model.editing == [true, false, true, false])
    }

    @Test
    func theValueStaysInTheRange() throws {
        let model = Model(9)
        try model.click(up: true, step: 5)
        #expect(model.value == 10)
        // Nothing is left in this direction, so the control offers none.
        try model.click(up: true)
        #expect(model.value == 10)
        #expect(model.editing == [true, false])
        try model.click(up: false, step: 20)
        #expect(model.value == 0)
    }
}
#endif
