//
//  CAHostingLayerHoverTests.swift
//  OpenSwiftUITests

#if os(macOS)
import CoreGraphics
import Foundation
import OpenSwiftUI
@_spi(ForUIKitOnly)
@_spi(ForAppKitOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import QuartzCore
import Testing

@MainActor
@Suite(.tags(.aigc))
struct CAHostingLayerHoverTests {
    @Test
    func onHoverEntersMovesAndExits() {
        var events: [Bool] = []
        let layer = CAHostingLayer(rootView: Color.red.frame(width: 100, height: 80).onHover { events.append($0) })
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 80)
        layer._renderForTest(interval: 0)

        #expect(layer.hover(at: CGPoint(x: 50, y: 40)) == true)
        #expect(events == [true])

        // Moving inside the same region does not re-fire onHover.
        #expect(layer.hover(at: CGPoint(x: 60, y: 45)) == true)
        #expect(events == [true])

        // Non-finite points are rejected without altering hover state.
        #expect(layer.hover(at: CGPoint(x: .nan, y: 40)) == false)
        #expect(events == [true])

        // Moving outside or passing nil exits the region.
        #expect(layer.hover(at: CGPoint(x: 150, y: 40)) == false)
        #expect(events == [true, false])

        #expect(layer.hover(at: CGPoint(x: 10, y: 10)) == true)
        #expect(layer.hover(at: nil) == false)
        #expect(events == [true, false, true, false])
    }

    @Test
    func continuousHoverReportsLocalAndGlobalCoordinates() {
        var localPhases: [HoverPhase] = []
        var globalPhases: [HoverPhase] = []
        var namedPhases: [HoverPhase] = []
        let root = HStack(spacing: 0) {
            Color.clear.frame(width: 40, height: 60)
            Color.red
                .frame(width: 80, height: 60)
                .onContinuousHover(coordinateSpace: .local) { localPhases.append($0) }
                .onContinuousHover(coordinateSpace: .global) { globalPhases.append($0) }
                .onContinuousHover(coordinateSpace: .named("custom")) { namedPhases.append($0) }
        }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 120, height: 60)
        layer._renderForTest(interval: 0)

        #expect(layer.hover(at: CGPoint(x: 70, y: 25)) == true)
        #expect(localPhases == [.active(CGPoint(x: 30, y: 25))])
        #expect(globalPhases == [.active(CGPoint(x: 70, y: 25))])
        #expect(namedPhases == [.active(CGPoint(x: 30, y: 25))])

        #expect(layer.hover(at: CGPoint(x: 90, y: 35)) == true)
        #expect(localPhases.last == .active(CGPoint(x: 50, y: 35)))
        #expect(globalPhases.last == .active(CGPoint(x: 90, y: 35)))

        // Non-finite points do not exit active continuous hover regions.
        #expect(layer.hover(at: CGPoint(x: .infinity, y: 35)) == false)
        #expect(localPhases.last == .active(CGPoint(x: 50, y: 35)))

        // Moving outside bounds emits .ended.
        #expect(layer.hover(at: CGPoint(x: 10, y: 35)) == false)
        #expect(localPhases.last == .ended)
        #expect(globalPhases.last == .ended)
        #expect(namedPhases.last == .ended)

        #expect(layer.hover(at: CGPoint(x: 70, y: 25)) == true)
        #expect(layer.hover(at: nil) == false)
        #expect(localPhases.last == .ended)
        #expect(globalPhases.last == .ended)
    }

    @Test
    func overlappingHoverTargetsBothReceiveEvents() {
        var outer: [Bool] = []
        var inner: [Bool] = []
        let root = Color.red
            .frame(width: 60, height: 60)
            .onHover { inner.append($0) }
            .frame(width: 120, height: 120)
            .onHover { outer.append($0) }
        let layer = CAHostingLayer(rootView: root)
        layer.frame = CGRect(x: 0, y: 0, width: 120, height: 120)
        layer._renderForTest(interval: 0)

        #expect(layer.hover(at: CGPoint(x: 60, y: 60)) == true)
        #expect(outer == [true] && inner == [true])

        #expect(layer.hover(at: CGPoint(x: 10, y: 10)) == true)
        #expect(outer == [true] && inner == [true, false])

        #expect(layer.hover(at: nil) == false)
        #expect(outer == [true, false] && inner == [true, false])
    }

    @Test
    func disappearingViewUnregistersHoverRegion() {
        var events: [Bool] = []
        struct ConditionalHover: View {
            var show: Bool
            var onHover: (Bool) -> Void
            var body: some View {
                Group {
                    if show {
                        Color.red.frame(width: 80, height: 80).onHover(perform: onHover)
                    } else {
                        Color.clear.frame(width: 80, height: 80)
                    }
                }
            }
        }
        let layer = CAHostingLayer(rootView: ConditionalHover(show: true, onHover: { events.append($0) }))
        layer.frame = CGRect(x: 0, y: 0, width: 80, height: 80)
        layer._renderForTest(interval: 0)

        #expect(layer.hover(at: CGPoint(x: 40, y: 40)) == true)
        #expect(events == [true])

        layer.rootView = ConditionalHover(show: false, onHover: { events.append($0) })
        layer._renderForTest(interval: 0.016)
        events.removeAll()

        #expect(layer.hover(at: CGPoint(x: 40, y: 40)) == false)
        #expect(events.isEmpty)
    }

    @Test
    func reentrantHoverCancelsStaleDelivery() {
        var second: [Bool] = []
        let registry = LayerHoverRegistry()
        let id1 = NSObject()
        let id2 = NSObject()
        registry.update(id: ObjectIdentifier(id1), frame: CGRect(x: 0, y: 0, width: 50, height: 50), isContinuous: false) { point, _ in
            if point != nil {
                _ = registry.hover(at: nil)
            }
        }
        registry.update(id: ObjectIdentifier(id2), frame: CGRect(x: 0, y: 0, width: 50, height: 50), isContinuous: false) { point, _ in
            second.append(point != nil)
        }
        withExtendedLifetime((id1, id2)) {
            #expect(registry.hover(at: CGPoint(x: 10, y: 10)) == true)
        }
        #expect(second.isEmpty)
    }
}
#endif
