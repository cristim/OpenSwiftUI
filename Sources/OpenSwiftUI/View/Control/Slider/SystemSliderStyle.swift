//
//  SystemSliderStyle.swift
//  OpenSwiftUI
//
//  Audited for 3.5.2
//  Status: WIP
//  ID: 8AA246B2E0E916EFA5AD706DCC8A0FE8

#if os(macOS)
import AppKit

// Darling fork: the system slider is an NSSlider (the value is normalized to 0 ... 1 by Slider).
private struct SystemSliderStyle: SliderStyle {
    func body(configuration: Slider<SliderStyleLabel, SliderStyleValueLabel>) -> some View {
        PlatformSlider(value: configuration.$value, onEditingChanged: configuration.onEditingChanged)
    }
}

private struct PlatformSlider: NSViewRepresentable {
    @Binding var value: Double
    var onEditingChanged: (Bool) -> Void

    final class Coordinator: NSObject {
        var parent: PlatformSlider

        init(_ parent: PlatformSlider) {
            self.parent = parent
        }

        @objc func valueChanged(_ sender: NSSlider) {
            let isMouseDown = NSApp.currentEvent?.type == .leftMouseDown
            if isMouseDown {
                parent.onEditingChanged(true)
            }
            parent.value = sender.doubleValue
            if NSApp.currentEvent?.type == .leftMouseUp {
                parent.onEditingChanged(false)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NSSlider(
            value: value,
            minValue: 0,
            maxValue: 1,
            target: context.coordinator,
            action: #selector(Coordinator.valueChanged(_:))
        )
        slider.isContinuous = true
        return slider
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        context.coordinator.parent = self
        if slider.doubleValue != value {
            slider.doubleValue = value
        }
    }
}
#else
// TODO
private struct SystemSliderStyle: SliderStyle {
    func body(configuration: Slider<SliderStyleLabel, SliderStyleValueLabel>) -> some View {
        EmptyView()
    }
}
#endif

extension AnySliderStyle {
    static let `default` = AnySliderStyle(style: SystemSliderStyle())
}
