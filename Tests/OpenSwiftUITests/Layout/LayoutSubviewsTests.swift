// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
struct LayoutSubviewsTests {
    private final class Record {
        var widths: [String: [CGFloat]] = [:]
    }

    private struct Slicing: Layout {
        let record: Record

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            func widths(_ slice: Subviews) -> [CGFloat] {
                slice.map { $0.sizeThatFits(.unspecified).width }
            }
            record.widths = [
                "all": widths(subviews),
                "dropFirst": widths(subviews.dropFirst()),
                "prefix": widths(subviews.prefix(2)),
                "middle": widths(subviews[1 ..< 3]),
                "nested": widths(subviews.dropFirst().dropFirst()),
                "empty": widths(subviews[2 ..< 2]),
            ]
            return CGSize(width: 100, height: 10)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {}
    }

    @Test
    func aSliceHoldsOnlyItsSubviews() {
        let record = Record()
        let host = NSHostingView(rootView: Slicing(record: record) {
            Color.red.frame(width: 10, height: 10)
            Color.red.frame(width: 20, height: 10)
            Color.red.frame(width: 30, height: 10)
            Color.red.frame(width: 40, height: 10)
        })
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        host.layoutSubtreeIfNeeded()
        #expect(record.widths["all"] == [10, 20, 30, 40])
        #expect(record.widths["dropFirst"] == [20, 30, 40])
        #expect(record.widths["prefix"] == [10, 20])
        #expect(record.widths["middle"] == [20, 30])
        #expect(record.widths["nested"] == [30, 40])
        #expect(record.widths["empty"] == [])
    }
}
#endif
