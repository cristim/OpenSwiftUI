// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
struct FlipForRightToLeftTests {
    /// The left edge of a view of 20 points that comes before one of 80 points.
    private func position(flips: Bool, direction: LayoutDirection) throws -> CGFloat {
        final class Result { var x: CGFloat? }
        let result = Result()
        let content = HStack(spacing: 0) {
            Color.red.frame(width: 20, height: 10).background {
                GeometryReader { proxy in
                    let _ = (result.x = proxy.frame(in: .named("root")).minX)
                    Color.clear
                }
            }
            Color.blue.frame(width: 80, height: 10)
        }
        .flipsForRightToLeftLayoutDirection(flips)
        .environment(\.layoutDirection, direction)
        .coordinateSpace(name: "root")
        let host = NSHostingView(rootView: content)
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 10)
        host.layoutSubtreeIfNeeded()
        return try #require(result.x)
    }

    @Test
    func onlyAnEnabledFlipInARightToLeftLayoutMirrors() throws {
        #expect(try position(flips: true, direction: .leftToRight) == 0)
        #expect(try position(flips: false, direction: .rightToLeft) == 80)
        #expect(try position(flips: true, direction: .rightToLeft) == 0)
    }
}
#endif
