// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenObservation
import OpenSwiftUI
import Testing

@MainActor
private final class MarkerView: NSView {
    var id = 0
}

private struct Marker: NSViewRepresentable {
    let id: Int

    func makeNSView(context: Context) -> MarkerView {
        MarkerView(frame: .zero)
    }

    func updateNSView(_ view: MarkerView, context: Context) {
        view.id = id
    }
}

/// Written out because AppKit brings in the macro of the same name of the system's Observation.
private final class Model: OpenObservation.Observable {
    private let registrar = OpenObservation.ObservationRegistrar()
    private var storage = 5

    var id: Int {
        get {
            registrar.access(self, keyPath: \.id)
            return storage
        }
        set {
            registrar.withMutation(of: self, keyPath: \.id) { storage = newValue }
        }
    }
}

/// Moves its content inside a width that stays the same.
private struct Shifted<Content: View>: View {
    let leading: Model
    let content: Content

    var body: some View {
        content
            .padding(.leading, CGFloat(leading.id))
            .padding(.trailing, CGFloat(50 - leading.id))
    }
}

private struct SumKey: PreferenceKey {
    static let defaultValue = 9

    static func reduce(value: inout Int, nextValue: () -> Int) {
        value += nextValue()
    }
}

private struct BoundsKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

private struct FramesKey: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []

    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value += nextValue()
    }
}

private struct Placed: Equatable {
    var id: Int
    var frame: CGRect

    init(_ id: Int, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
        self.id = id
        frame = CGRect(x: x, y: y, width: width, height: height)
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
        // The default options shrink the window to its content.
        host.sizingOptions = []
        host.frame = frame
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
    }

    /// The markers from back to front, with their frames measured from the top left corner.
    var placed: [Placed] {
        func markers(in view: NSView) -> [MarkerView] {
            ((view as? MarkerView).map { [$0] } ?? []) + view.subviews.flatMap { markers(in: $0) }
        }
        return markers(in: host).map { marker in
            let frame = marker.convert(marker.bounds, to: host)
            let y = host.isFlipped ? frame.minY : host.bounds.height - frame.maxY
            return Placed(marker.id, frame.minX, y, frame.width, frame.height)
        }
    }

    func expect(_ expected: [Placed], at location: SourceLocation = #_sourceLocation) {
        let end = Date().addingTimeInterval(3)
        while placed != expected && Date() < end {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
        #expect(placed == expected, sourceLocation: location)
    }
}

@MainActor
struct AppKitPreferenceLayerTests {
    // The 80 by 40 primary view is centered in the window, so it starts at (60, 30).
    private func primary(_ value: Int?) -> some View {
        HStack(spacing: 0) {
            if let value {
                Marker(id: 1).preference(key: SumKey.self, value: value)
            } else {
                Marker(id: 1)
            }
        }
        .frame(width: 80, height: 40)
    }

    @Test
    func theOverlayIsInFrontAndCentered() {
        let stage = Stage(primary(5).overlayPreferenceValue(SumKey.self) {
            Marker(id: $0).frame(width: 10, height: 10)
        })
        defer { stage.window.close() }
        stage.expect([Placed(1, 60, 30, 80, 40), Placed(5, 95, 45, 10, 10)])
    }

    @Test
    func theBackgroundIsBehindAndCentered() {
        let stage = Stage(primary(5).backgroundPreferenceValue(SumKey.self) {
            Marker(id: $0).frame(width: 10, height: 10)
        })
        defer { stage.window.close() }
        stage.expect([Placed(5, 95, 45, 10, 10), Placed(1, 60, 30, 80, 40)])
    }

    @Test
    func theAlignmentPlacesTheLayer() {
        let stage = Stage(primary(5)
            .overlayPreferenceValue(SumKey.self, alignment: .bottomTrailing) {
                Marker(id: $0).frame(width: 10, height: 10)
            }
            .backgroundPreferenceValue(SumKey.self, alignment: .topLeading) {
                Marker(id: $0 + 1).frame(width: 20, height: 10)
            })
        defer { stage.window.close() }
        stage.expect([Placed(6, 60, 30, 20, 10), Placed(1, 60, 30, 80, 40), Placed(5, 130, 60, 10, 10)])
    }

    @Test
    func aViewWithoutTheValueGivesTheDefault() {
        let stage = Stage(primary(nil).overlayPreferenceValue(SumKey.self) {
            Marker(id: $0).frame(width: 10, height: 10)
        })
        defer { stage.window.close() }
        stage.expect([Placed(1, 60, 30, 80, 40), Placed(9, 95, 45, 10, 10)])
    }

    @Test
    func theLayerFollowsTheValue() {
        func content(_ value: Int) -> some View {
            primary(value).overlayPreferenceValue(SumKey.self) {
                Marker(id: $0).frame(width: 10, height: 10)
            }
        }
        let stage = Stage(content(5))
        defer { stage.window.close() }
        stage.expect([Placed(1, 60, 30, 80, 40), Placed(5, 95, 45, 10, 10)])
        stage.host.rootView = content(7)
        stage.expect([Placed(1, 60, 30, 80, 40), Placed(7, 95, 45, 10, 10)])
    }

    @Test
    func theLayerFollowsAnObservableModel() {
        let model = Model()
        let stage = Stage(primary(5).overlayPreferenceValue(SumKey.self) { _ in
            Marker(id: model.id).frame(width: 10, height: 10)
        })
        defer { stage.window.close() }
        stage.expect([Placed(1, 60, 30, 80, 40), Placed(5, 95, 45, 10, 10)])
        model.id = 7
        stage.expect([Placed(1, 60, 30, 80, 40), Placed(7, 95, 45, 10, 10)])
    }

    // The outer reader gets the value of the primary view and the one the inner layer sets, in that order.
    @Test
    func anOuterReaderSeesTheViewAndItsLayer() {
        let stage = Stage(primary(5)
            .overlayPreferenceValue(SumKey.self) {
                Marker(id: $0).frame(width: 10, height: 10).preference(key: SumKey.self, value: 20)
            }
            .overlayPreferenceValue(SumKey.self, alignment: .topLeading) {
                Marker(id: $0).frame(width: 10, height: 10)
            })
        defer { stage.window.close() }
        stage.expect([
            Placed(1, 60, 30, 80, 40),
            Placed(5, 95, 45, 10, 10),
            Placed(25, 60, 30, 10, 10),
        ])
    }

    @Test
    func anAnchorIsReadInTheCoordinatesOfTheLayer() {
        let stage = Stage(Marker(id: 1)
            .frame(width: 30, height: 20)
            .anchorPreference(key: BoundsKey.self, value: .bounds) { $0 }
            .padding(.leading, 50)
            .padding(.bottom, 20)
            .overlayPreferenceValue(BoundsKey.self) { anchor in
                GeometryReader { proxy in
                    let bounds = anchor.map { proxy[$0] } ?? .zero
                    Marker(id: 2)
                        .frame(width: bounds.width, height: bounds.height)
                        .padding(.leading, bounds.minX)
                        .padding(.top, bounds.minY)
                }
            })
        defer { stage.window.close() }
        // The padded view is 80 by 40; the marker sits in its top trailing corner.
        stage.expect([Placed(1, 110, 30, 30, 20), Placed(2, 110, 30, 30, 20)])
    }

    @Test
    func aTransformAddsToTheAnchorsOfTheView() {
        func marker(_ id: Int, _ bounds: CGRect) -> some View {
            Marker(id: id)
                .frame(width: bounds.width, height: bounds.height)
                .padding(.leading, bounds.minX)
                .padding(.top, bounds.minY)
        }
        let stage = Stage(Marker(id: 1)
            .frame(width: 30, height: 20)
            .anchorPreference(key: FramesKey.self, value: .bounds) { [$0] }
            .padding(.leading, 50)
            .padding(.bottom, 20)
            .transformAnchorPreference(key: FramesKey.self, value: .bounds) { $0.append($1) }
            .overlayPreferenceValue(FramesKey.self) { anchors in
                GeometryReader { proxy in
                    ZStack(alignment: .topLeading) {
                        marker(2, anchors.first.map { proxy[$0] } ?? .zero)
                        marker(3, anchors.dropFirst().first.map { proxy[$0] } ?? .zero)
                    }
                }
            })
        defer { stage.window.close() }
        stage.expect([Placed(1, 110, 30, 30, 20), Placed(2, 110, 30, 30, 20), Placed(3, 60, 30, 80, 40)])
    }

    // The padded view stays 80 by 40 and no modifier of a preference changes, so only the position of the
    // marker tells the layer that it moved.
    @Test
    func theLayerFollowsAMovedAnchor() {
        let leading = Model()
        leading.id = 50
        let marker = Marker(id: 1)
            .frame(width: 30, height: 20)
            .anchorPreference(key: BoundsKey.self, value: .bounds) { $0 }
        let stage = Stage(Shifted(leading: leading, content: marker)
            .padding(.bottom, 20)
            .overlayPreferenceValue(BoundsKey.self) { anchor in
                GeometryReader { proxy in
                    let bounds = anchor.map { proxy[$0] } ?? .zero
                    Marker(id: 2)
                        .frame(width: bounds.width, height: bounds.height)
                        .padding(.leading, bounds.minX)
                        .padding(.top, bounds.minY)
                }
            })
        defer { stage.window.close() }
        stage.expect([Placed(1, 110, 30, 30, 20), Placed(2, 110, 30, 30, 20)])
        leading.id = 10
        stage.expect([Placed(1, 70, 30, 30, 20), Placed(2, 70, 30, 30, 20)])
    }
}
#endif
