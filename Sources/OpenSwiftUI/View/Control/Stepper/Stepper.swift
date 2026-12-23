// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// A control that performs increment and decrement actions.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct Stepper<Label: View>: View {
    private let label: Label
    private let onIncrement: (() -> Void)?
    private let onDecrement: (() -> Void)?
    private let onEditingChanged: (Bool) -> Void

    /// Creates a stepper with a custom label. A `nil` action disables that direction.
    public init(
        @ViewBuilder label: () -> Label,
        onIncrement: (() -> Void)?,
        onDecrement: (() -> Void)?,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.label = label()
        self.onIncrement = onIncrement
        self.onDecrement = onDecrement
        self.onEditingChanged = onEditingChanged
    }

    @MainActor
    public var body: some View {
        HStack {
            if #available(OpenSwiftUI_v6_0, *) {
                TextFieldLabel(label: label)
            } else {
                label
            }
            AppKitStepper(onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged)
        }
    }
}

@available(*, unavailable)
extension Stepper: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension Stepper where Label == Text {
    /// Creates a stepper with a localized title. A `nil` action disables that direction.
    public init(
        _ titleKey: LocalizedStringKey,
        onIncrement: (() -> Void)?,
        onDecrement: (() -> Void)?,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init(
            label: { Text(titleKey) },
            onIncrement: onIncrement,
            onDecrement: onDecrement,
            onEditingChanged: onEditingChanged
        )
    }

    /// Creates a stepper with a localized title that changes a value by `step` and keeps it in `bounds`. At an end of
    /// the range, the direction that leaves it is disabled.
    public init<V>(
        _ titleKey: LocalizedStringKey,
        value: Binding<V>,
        in bounds: ClosedRange<V>,
        step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V: Strideable {
        // GUESS: a step that would leave the range stops at its end.
        func change(by step: V.Stride) -> (() -> Void)? {
            let current = value.wrappedValue
            let next = min(max(current.advanced(by: step), bounds.lowerBound), bounds.upperBound)
            guard next != current else { return nil }
            return { value.wrappedValue = next }
        }
        self.init(
            titleKey,
            onIncrement: change(by: step),
            onDecrement: change(by: -step),
            onEditingChanged: onEditingChanged
        )
    }
}

private struct AppKitStepper: NSViewRepresentable {
    var onIncrement: (() -> Void)?
    var onDecrement: (() -> Void)?
    var onEditingChanged: (Bool) -> Void

    func makeNSView(context: Context) -> NSStepper {
        let view = NSStepper()
        view.valueWraps = false
        view.increment = 1
        view.target = context.coordinator
        view.action = #selector(Coordinator.step(_:))
        return view
    }

    // The stepper rests at zero between clicks, so the sign of its value gives the direction,
    // and a range that ends at zero disables a direction without an action.
    func updateNSView(_ view: NSStepper, context: Context) {
        context.coordinator.parent = self
        view.minValue = onDecrement == nil ? 0 : -1
        view.maxValue = onIncrement == nil ? 0 : 1
        view.doubleValue = 0
        view.isEnabled = context.environment.isEnabled && (onIncrement != nil || onDecrement != nil)
    }

    static func dismantleNSView(_ view: NSStepper, coordinator: Coordinator) {
        view.target = nil
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: PlatformViewCoordinator {
        var parent: AppKitStepper

        init(parent: AppKitStepper) {
            self.parent = parent
        }

        @objc func step(_ stepper: NSStepper) {
            let value = stepper.doubleValue
            stepper.doubleValue = 0
            guard value != 0 else { return }
            parent.onEditingChanged(true)
            if value > 0 {
                parent.onIncrement?()
            } else {
                parent.onDecrement?()
            }
            parent.onEditingChanged(false)
        }
    }
}
#endif
