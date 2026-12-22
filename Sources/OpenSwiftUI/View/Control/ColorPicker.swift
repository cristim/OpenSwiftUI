//
//  ColorPicker.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
import Foundation
#endif
public import OpenSwiftUICore

/// A control that shows a color and lets the user change it in the color panel.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public nonisolated struct ColorPicker<Label: View>: View {
    @Binding private var selection: Color
    private let supportsOpacity: Bool
    private let label: Label

    @MainActor
    @preconcurrency
    public var body: some View {
        #if os(macOS)
        HStack {
            label
            AppKitColorWell(selection: $selection, supportsOpacity: supportsOpacity)
                .frame(width: 44, height: 23)
        }
        #else
        label
        #endif
    }
}

@available(*, unavailable)
extension ColorPicker: Sendable {}

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension ColorPicker where Label == Text {
    /// Creates a color picker with a localized title.
    nonisolated public init(_ titleKey: LocalizedStringKey, selection: Binding<Color>, supportsOpacity: Bool = true) {
        _selection = selection
        self.supportsOpacity = supportsOpacity
        label = Text(titleKey)
    }
}

#if os(macOS)
// Darling's NSColorWell declares the color as a pair of methods, not a property.
extension NSColorWell {
    fileprivate var shownColor: NSColor! {
        get {
            #if OPENSWIFTUI_DARLING
            color()
            #else
            color
            #endif
        }
        set {
            #if OPENSWIFTUI_DARLING
            setColor(newValue)
            #else
            color = newValue
            #endif
        }
    }
}

private struct AppKitColorWell: NSViewRepresentable {
    @Binding var selection: Color
    var supportsOpacity: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(selection: $selection)
    }

    func makeNSView(context: Context) -> NSColorWell {
        let well = NSColorWell(frame: .zero)
        well.target = context.coordinator
        well.action = #selector(Coordinator.colorChanged(_:))
        return well
    }

    func updateNSView(_ well: NSColorWell, context: Context) {
        let coordinator = context.coordinator
        coordinator.selection = $selection
        coordinator.supportsOpacity = supportsOpacity
        coordinator.environment = context.environment
        well.supportsAlpha = supportsOpacity
        well.isEnabled = context.environment.isEnabled
        // An active well keeps receiving the panel's colors while disabled.
        if !context.environment.isEnabled { well.deactivate() }
        coordinator.update(well)
    }

    static func dismantleNSView(_ well: NSColorWell, coordinator: Coordinator) {
        well.deactivate()
        well.target = nil
        well.action = nil
    }

    @MainActor
    final class Coordinator: NSObject {
        var selection: Binding<Color>
        var supportsOpacity = true
        var environment = EnvironmentValues()
        private var value: Color?
        private var resolved: Color.Resolved?
        private var wellColor: NSColor?

        init(selection: Binding<Color>) {
            self.selection = selection
        }

        func update(_ well: NSColorWell) {
            let newValue = selection.wrappedValue
            let newResolved = newValue.provider.resolve(in: environment)
            guard newValue != value || newResolved != resolved else { return }
            // Changed from outside: an open color panel must not write into what is shown now.
            if value != nil, newValue != value { well.deactivate() }
            value = newValue
            resolved = newResolved
            well.shownColor = (newResolved.kitColor as! NSColor)
            wellColor = well.shownColor
        }

        @objc func colorChanged(_ well: NSColorWell) {
            // Darling's AppKit accepts a dropped color on a disabled well.
            guard well.isEnabled else { well.shownColor = wellColor; return }
            // Activating a well sends its action with the color it already shows.
            guard let picked = well.shownColor, picked != wellColor else { return }
            wellColor = picked
            let opaque: NSColor = supportsOpacity ? picked : picked.withAlphaComponent(1)
            let written = Color(nsColor: opaque)
            value = written
            resolved = written.provider.resolve(in: environment)
            selection.wrappedValue = written
        }
    }
}
#endif
