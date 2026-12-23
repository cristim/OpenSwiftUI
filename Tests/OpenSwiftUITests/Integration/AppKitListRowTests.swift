// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
private final class ProbeView: NSView {
    var id = 0
}

private struct Probe: NSViewRepresentable {
    let id: Int

    func makeNSView(context: Context) -> ProbeView {
        ProbeView(frame: .zero)
    }

    func updateNSView(_ view: ProbeView, context: Context) {
        view.id = id
    }
}

/// Shows `content` in a 200 by 200 window and returns the probes' frames from the top left corner.
@MainActor
private func probeFrames<Content: View>(_ content: Content) -> [Int: CGRect] {
    let frame = CGRect(x: 0, y: 0, width: 200, height: 200)
    let host = NSHostingView(rootView: content.frame(width: 200, height: 200))
    host.frame = frame
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    host.layoutSubtreeIfNeeded()

    var frames: [Int: CGRect] = [:]
    func visit(_ view: NSView) {
        if let probe = view as? ProbeView {
            let rect = probe.convert(probe.bounds, to: host)
            let y = host.isFlipped ? rect.minY : host.bounds.height - rect.maxY
            frames[probe.id] = CGRect(x: rect.minX, y: y, width: rect.width, height: rect.height)
        }
        view.subviews.forEach(visit)
    }
    visit(host)
    return frames
}

@MainActor
struct AppKitListRowTests {
    private let noSelection: Binding<Set<Int>>? = nil

    @Test
    func rowInsetsReplaceTheMarginsOfOneRow() throws {
        let insets = EdgeInsets(top: 3, leading: 20, bottom: 7, trailing: 40)
        let frames = probeFrames(List(selection: noSelection) {
            Probe(id: 1).frame(height: 30).listRowInsets(insets)
            Probe(id: 2).frame(height: 30)
        })
        let inset = try #require(frames[1])
        let plain = try #require(frames[2])
        #expect(inset.minX - plain.minX == 20)
        #expect(plain.maxX - inset.maxX == 40)
        #expect(plain.minY - inset.maxY == 7)
        #expect(inset.minY == 3)
    }

    @Test
    func nilInsetsKeepTheMargins() throws {
        let frames = probeFrames(List(selection: noSelection) {
            Probe(id: 1).frame(height: 30).listRowInsets(nil)
            Probe(id: 2).frame(height: 30)
        })
        let first = try #require(frames[1])
        let second = try #require(frames[2])
        #expect(first.minX == second.minX && first.width == second.width)
        #expect(first.minY == 0 && second.minY == 30)
    }

    @Test
    func rowBackgroundFillsTheRowBehindItsInsets() throws {
        let frames = probeFrames(List(selection: noSelection) {
            Probe(id: 1).frame(height: 30)
                .listRowInsets(EdgeInsets(top: 5, leading: 10, bottom: 5, trailing: 10))
                .listRowBackground(Probe(id: 2))
            Probe(id: 3).frame(height: 30).listRowBackground(nil as Probe?)
        })
        let content = try #require(frames[1])
        let background = try #require(frames[2])
        #expect(background == content.insetBy(dx: -10, dy: -5))
        #expect(frames[3]?.minY == background.maxY)
    }

    @Test
    func separatorEdgesAreSetOneByOne() {
        var value = ListRowSeparatorTraitKey.defaultValue
        #expect(value == .init(top: .automatic, bottom: .automatic))
        func apply<V: View>(_ view: V) {
            let modifier = Mirror(reflecting: view).descendant("modifier", "transform")
            (modifier as? (inout ListRowSeparatorTraitKey.Value) -> Void)?(&value)
        }
        apply(Text("Row").listRowSeparator(.visible, edges: .top))
        #expect(value == .init(top: .visible, bottom: .automatic))
        apply(Text("Row").listRowSeparator(.hidden, edges: .bottom))
        #expect(value == .init(top: .visible, bottom: .hidden))
        apply(Text("Row").listRowSeparator(.automatic))
        #expect(value == .init())
    }

    @Test
    func separatorsKeepTheRowSizeAndFollowTheGuides() throws {
        let frames = probeFrames(VStack(spacing: 0) {
            ListRowSeparatorLayout(edges: [.top, .bottom]) {
                Probe(id: 1).frame(height: 30)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 25 }
                    .alignmentGuide(.listRowSeparatorTrailing) { $0.width - 5 }
                Probe(id: 2)
                Probe(id: 3)
            }
            Probe(id: 4).frame(height: 10)
        })
        let row = try #require(frames[1])
        #expect(row.width == 200 && row.height == 30)
        #expect(frames[2] == CGRect(x: 25, y: row.minY, width: 170, height: 1))
        #expect(frames[3] == CGRect(x: 25, y: row.maxY - 1, width: 170, height: 1))
        #expect(frames[4]?.minY == row.maxY)
    }
}
#endif
