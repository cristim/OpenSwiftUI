// Copyright (C) 2026 Darling contributors

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
@Suite(.serialized)
struct ColumnsFormStyleTests {
    private struct Probe: NSViewRepresentable {
        let view: NSView
        func makeNSView(context: Context) -> NSView { view }
        func updateNSView(_ view: NSView, context: Context) {}
    }

    private let probes = [NSView(), NSView(), NSView()]

    private func value(_ index: Int, width: CGFloat? = nil, height: CGFloat? = 20) -> some View {
        Color.clear.frame(width: width, height: height).background { Probe(view: probes[index]) }
    }

    private func label(width: CGFloat) -> some View {
        Color.clear.frame(width: width, height: 20)
    }

    private func frames(_ content: some View) -> [CGRect] {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: Form { content }.formStyle(.columns).frame(width: 300, height: 200, alignment: .topLeading))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        host.layoutSubtreeIfNeeded()
        return probes.filter { $0.isDescendant(of: host) }.map { $0.convert($0.bounds, to: host) }
    }

    @Test
    func theValuesStartOnOneLine() {
        let frames = frames(Group {
            LabeledContent { value(0, width: 50) } label: { label(width: 80) }
            LabeledContent { value(1) } label: { label(width: 30) }
            value(2, width: 60)
        })
        #expect(frames == [
            CGRect(x: 88, y: 0, width: 50, height: 20),
            CGRect(x: 88, y: 28, width: 212, height: 20),
            CGRect(x: 88, y: 56, width: 60, height: 20),
        ])
    }

    @Test
    func aFlexibleRowGetsTheRemainingHeight() {
        let frames = frames(Group {
            value(0)
            value(1, height: nil)
            value(2)
        })
        #expect(frames.map(\.height) == [20, 144, 20])
        #expect(frames.map(\.minX) == [0, 0, 0])
    }

    @Test
    func hiddenLabelsTakeNoSpace() {
        let content = LabeledContent { value(0) } label: { label(width: 80) }.labelsHidden()
        #expect(frames(content) == [CGRect(x: 0, y: 0, width: 300, height: 20)])
    }
}
#endif
