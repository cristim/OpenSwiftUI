// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

private struct Probe: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ view: NSView, context: Context) {}
}

@MainActor
@Suite(.serialized)
struct GridCellModifierTests {
    private let probe = NSView()

    /// The frame of the probe in a grid laid out in 300 by 200 points.
    private func frame(in content: some View) -> CGRect {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: content.frame(width: 300, height: 200, alignment: .topLeading))
        host.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        host.layoutSubtreeIfNeeded()
        return probe.convert(probe.bounds, to: host)
    }

    private func grid(_ cell: some View) -> some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow { Color.red.frame(width: 100, height: 60) }
            GridRow { cell }
        }
    }

    @Test
    func anchorPlacesTheCell() {
        let cell = Probe(view: probe).frame(width: 20, height: 10)
        #expect(frame(in: grid(cell)) == CGRect(x: 40, y: 60, width: 20, height: 10))
        let anchored = ModifiedContent(content: cell, modifier: _GridAnchorModifier(anchor: .trailing))
        #expect(frame(in: grid(anchored)) == CGRect(x: 80, y: 60, width: 20, height: 10))
        #expect(frame(in: grid(cell.gridCellAnchor(.trailing))) == CGRect(x: 80, y: 60, width: 20, height: 10))
    }

    @Test
    func theColumnIsAligned() {
        let cell = Probe(view: probe).frame(width: 20, height: 10)
        let aligned = ModifiedContent(content: cell, modifier: _GridAlignmentModifier(guide: .trailing))
        #expect(frame(in: grid(aligned)) == CGRect(x: 80, y: 60, width: 20, height: 10))
        #expect(frame(in: grid(cell.gridColumnAlignment(.leading))) == CGRect(x: 0, y: 60, width: 20, height: 10))
    }

    @Test
    func aCellSpansAtLeastOneColumn() {
        let cell = Probe(view: probe).frame(width: 20, height: 10)
        for columns in [0, -1] {
            #expect(frame(in: grid(cell.gridCellColumns(columns))) == CGRect(x: 40, y: 60, width: 20, height: 10))
        }
    }

    @Test
    func unsizedAxesDoNotWidenTheColumn() {
        let cell = Probe(view: probe).frame(minWidth: 20, idealWidth: 20, maxWidth: .infinity).frame(height: 10)
        #expect(frame(in: grid(cell)).width == 300)
        let unsized = ModifiedContent(content: cell, modifier: _GridUnsizedAxesModifier(axes: .horizontal))
        #expect(frame(in: grid(unsized)).width == 100)
        #expect(frame(in: grid(cell.gridCellUnsizedAxes(.horizontal))).width == 100)
    }

    @Test
    func aCellSpansColumns() {
        let content = Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                Color.red.frame(width: 100, height: 60)
                Color.red.frame(width: 50, height: 60)
            }
            GridRow { Probe(view: probe).frame(maxWidth: .infinity).frame(height: 10).gridCellColumns(2) }
        }
        #expect(frame(in: content.fixedSize()) == CGRect(x: 0, y: 60, width: 150, height: 10))
    }
}
#endif
