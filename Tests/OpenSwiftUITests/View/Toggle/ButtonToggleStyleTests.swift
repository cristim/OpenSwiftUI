// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
#endif
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore
import Testing

@MainActor
struct ButtonToggleStyleTests {
    private final class Model {
        var state: ToggleState
        init(_ state: ToggleState) { self.state = state }

        var configuration: ToggleStyleConfiguration {
            let binding = Binding(get: { self.state }, set: { self.state = $0 })
            return ToggleStyleConfiguration(
                label: .init(),
                isOn: binding.projecting(ToggleStateBool()),
                toggleState: binding,
                isMixed: state == .mixed,
                effect: .binding
            )
        }
    }

    private func button(_ model: Model) throws -> BorderedButtonSurface<ToggleStyleConfiguration.Label> {
        let body: Any = ButtonToggleStyle.button.makeBody(configuration: model.configuration)
        return try #require(body as? BorderedButtonSurface<ToggleStyleConfiguration.Label>)
    }

    @Test
    func theButtonIsFilledOnlyWhileTheToggleIsOn() throws {
        #expect(try !button(Model(.off)).prominent)
        #expect(try button(Model(.on)).prominent)
        #expect(try !button(Model(.mixed)).prominent)
    }

    @Test
    func pressingTheButtonChangesTheToggle() throws {
        let model = Model(.off)
        try button(model).action()
        #expect(model.state == .on)
        try button(model).action()
        #expect(model.state == .off)
    }
}

#if os(macOS)
@MainActor
private final class LabelProbeView: NSView {
    var born = 0
    var generation = 0
    var prominence = BackgroundProminence.standard
}

private struct LabelProbe: NSViewRepresentable {
    let born: Int
    let generation: Int
    let prominence: BackgroundProminence

    func makeNSView(context: Context) -> LabelProbeView {
        LabelProbeView(frame: .zero)
    }

    func updateNSView(_ view: LabelProbeView, context: Context) {
        view.born = born
        view.generation = generation
        view.prominence = prominence
    }
}

/// `born` is state: it stays the first generation for as long as the label keeps its identity.
private struct StatefulLabel: View {
    let generation: Int
    @Environment(\.backgroundProminence) private var prominence
    @State private var born: Int

    init(generation: Int) {
        self.generation = generation
        _born = State(initialValue: generation)
    }

    var body: some View {
        LabelProbe(born: born, generation: generation, prominence: prominence)
            .frame(width: 40, height: 20)
    }
}

/// Shows views in a 200 by 100 window.
@MainActor
private final class Stage<Content: View> {
    let host: NSHostingView<Content>
    let window: NSWindow

    init(_ content: Content) {
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        host = NSHostingView(rootView: content)
        host.sizingOptions = []
        host.frame = frame
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
    }

    func settle(until condition: () -> Bool) {
        let end = Date(timeIntervalSinceNow: 3)
        repeat {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
        } while !condition() && Date() < end
    }
}

@MainActor
private func labelProbe(in view: NSView) -> LabelProbeView? {
    (view as? LabelProbeView) ?? view.subviews.lazy.compactMap { labelProbe(in: $0) }.first
}

/// The color in the middle of a 200 by 100 layer.
@MainActor
private func middleColor(of layer: CALayer) throws -> (red: UInt8, green: UInt8, blue: UInt8) {
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(CGContext(
        data: nil, width: 200, height: 100, bitsPerComponent: 8, bytesPerRow: 800,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    layer.render(in: context)
    let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
    let offset = 50 * 800 + 100 * 4
    return (pixels[offset], pixels[offset + 1], pixels[offset + 2])
}

extension ButtonToggleStyleTests {
    @Test
    func theFilledButtonUsesTheTint() throws {
        // The label is empty, so the middle of the button shows its fill.
        let stage = Stage(Toggle(isOn: .constant(true)) { Color.clear.frame(width: 40, height: 20) }
            .toggleStyle(.button)
            .tint(Color(red: 0, green: 1, blue: 0))
            .frame(width: 200, height: 100))
        defer { stage.window.close() }
        let layer = try #require(stage.host.layer)
        stage.settle {
            guard let color = try? middleColor(of: layer) else { return false }
            return color.green > 200 && color.red < 80 && color.blue < 80
        }
        let color = try middleColor(of: layer)
        #expect(color.green > 200 && color.red < 80 && color.blue < 80)
    }

    @Test
    func theLabelKeepsItsStateWhenTheToggleChanges() throws {
        func content(_ generation: Int, _ isOn: Bool) -> some View {
            Toggle(isOn: .constant(isOn)) { StatefulLabel(generation: generation) }
                .toggleStyle(.button)
        }
        let stage = Stage(content(1, false))
        defer { stage.window.close() }
        for (generation, isOn) in [(1, false), (2, true), (3, false)] {
            stage.host.rootView = content(generation, isOn)
            stage.settle { labelProbe(in: stage.host)?.generation == generation }
            let probe = try #require(labelProbe(in: stage.host))
            #expect(probe.generation == generation)
            #expect(probe.born == 1)
            #expect(probe.prominence == (isOn ? .increased : .standard))
        }
    }
}
#endif
