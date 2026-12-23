// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import Foundation
public import OpenSwiftUICore

/// The parts of a date that a date picker shows.
@available(OpenSwiftUI_v1_0, *)
public struct DatePickerComponents: OptionSet, Sendable {
    // The values are those of the elements of NSDatePicker.
    public let rawValue: UInt

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    /// The hour and minute, in the format of the locale.
    public static let hourAndMinute = DatePickerComponents(rawValue: 0x0C)

    /// The day, month and year, in the format of the locale.
    public static let date = DatePickerComponents(rawValue: 0xE0)
}

/// A control for choosing a date.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct DatePicker<Label: View>: View {
    public typealias Components = DatePickerComponents

    @Binding private var selection: Date
    @Environment(\.labelsVisibility) private var labelsVisibility
    private let components: Components
    private let label: Label

    @MainActor
    @preconcurrency
    public var body: some View {
        HStack {
            if labelsVisibility != .hidden { label }
            AppKitDatePicker(selection: $selection, components: components)
        }
    }
}

@available(*, unavailable)
extension DatePicker: Sendable {}

@available(OpenSwiftUI_v1_0, *)
extension DatePicker where Label == Text {
    /// Creates a date picker with a localized title.
    nonisolated public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        displayedComponents: Components = [.hourAndMinute, .date]
    ) {
        _selection = selection
        components = displayedComponents
        label = Text(titleKey)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct AppKitDatePicker: NSViewRepresentable {
    @Binding var selection: Date
    var components: DatePickerComponents

    func makeCoordinator() -> Coordinator {
        Coordinator(selection: $selection)
    }

    func makeNSView(context: Context) -> NSDatePicker {
        let picker = NSDatePicker(frame: .zero)
        picker.datePickerStyle = .textFieldAndStepper
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.dateChanged(_:))
        return picker
    }

    func updateNSView(_ picker: NSDatePicker, context: Context) {
        context.coordinator.selection = $selection
        let environment = context.environment
        picker.datePickerElements = .init(rawValue: components.rawValue)
        picker.locale = environment.locale
        // Darling's date picker reads the time zone only from its calendar.
        var calendar = environment.calendar
        calendar.timeZone = environment.timeZone
        picker.calendar = calendar
        picker.timeZone = environment.timeZone
        picker.isEnabled = environment.isEnabled
        // Setting the same date again would end the editing of a part of it.
        if picker.dateValue != selection {
            picker.dateValue = selection
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        var selection: Binding<Date>

        init(selection: Binding<Date>) {
            self.selection = selection
        }

        @objc func dateChanged(_ picker: NSDatePicker) {
            selection.wrappedValue = picker.dateValue
            // The binding may have refused or changed the date.
            if picker.dateValue != selection.wrappedValue {
                picker.dateValue = selection.wrappedValue
            }
        }
    }
}
#endif
