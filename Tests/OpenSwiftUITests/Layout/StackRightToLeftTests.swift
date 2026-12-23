//
//  StackRightToLeftTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
private final class StackFrameLog {
    var frames: [String: CGRect] = [:]
}

private let stackSpaceName = "stackUnderTest"

@MainActor
private func stackItem(_ name: String, width: CGFloat, log: StackFrameLog) -> some View {
    Color.clear
        .frame(width: width, height: 10)
        .background(GeometryReader { proxy in
            stackItemRecorder(name, proxy: proxy, log: log)
        })
}

private func stackItemSpacing(left: CGFloat, right: CGFloat) -> Spacing {
    Spacing(minima: [
        .init(category: nil, edge: .left): .distance(left),
        .init(category: nil, edge: .right): .distance(right),
    ])
}

@MainActor
private func stackItemRecorder(_ name: String, proxy: GeometryProxy, log: StackFrameLog) -> Color {
    log.frames[name] = proxy.frame(in: CoordinateSpace.named(stackSpaceName))
    return Color.clear
}

/// The x origin of every item, measured from the left edge of `content`.
@MainActor
private func stackItemOrigins<Content: View>(
    _ direction: LayoutDirection,
    @ViewBuilder content: (StackFrameLog) -> Content
) -> [String: CGFloat] {
    let log = StackFrameLog()
    let root = content(log)
        .coordinateSpace(name: stackSpaceName)
        .environment(\.layoutDirection, direction)
    let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: root)
    host.sizingOptions = []
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    return log.frames.mapValues(\.minX)
}

@MainActor
struct StackRightToLeftTests {
    @Test(arguments: [
        (LayoutDirection.leftToRight, CGFloat(0), CGFloat(0), CGFloat(20)),
        (LayoutDirection.rightToLeft, CGFloat(0), CGFloat(80), CGFloat(0)),
        (LayoutDirection.leftToRight, CGFloat(10), CGFloat(0), CGFloat(30)),
        (LayoutDirection.rightToLeft, CGFloat(10), CGFloat(90), CGFloat(0)),
    ])
    func horizontalStack(direction: LayoutDirection, spacing: CGFloat, first: CGFloat, second: CGFloat) {
        let origins = stackItemOrigins(direction) { log in
            HStack(spacing: spacing) {
                stackItem("first", width: 20, log: log)
                stackItem("second", width: 80, log: log)
            }
        }
        #expect(origins == ["first": first, "second": second])
    }

    // Right to left, the first item is on the right, so its left edge meets
    // the second item's right edge: max(2, 16) instead of max(4, 8).
    @Test(arguments: [
        (LayoutDirection.leftToRight, CGFloat(0), CGFloat(28)),
        (LayoutDirection.rightToLeft, CGFloat(46), CGFloat(0)),
    ])
    func defaultSpacing(direction: LayoutDirection, first: CGFloat, second: CGFloat) {
        let origins = stackItemOrigins(direction) { log in
            HStack {
                stackItem("first", width: 20, log: log)
                    .spacing(stackItemSpacing(left: 2, right: 4))
                stackItem("second", width: 30, log: log)
                    .spacing(stackItemSpacing(left: 8, right: 16))
            }
        }
        #expect(origins == ["first": first, "second": second])
    }

    // HorizontalAlignment is not Sendable, so it can not be a test argument.
    @Test(arguments: [
        (LayoutDirection.leftToRight, [CGFloat(0), 30, 60]),
        (LayoutDirection.rightToLeft, [CGFloat(60), 30, 0]),
    ])
    func verticalStack(direction: LayoutDirection, narrow: [CGFloat]) {
        let alignments: [HorizontalAlignment] = [.leading, .center, .trailing]
        for (alignment, x) in zip(alignments, narrow) {
            let origins = stackItemOrigins(direction) { log in
                VStack(alignment: alignment, spacing: 0) {
                    stackItem("narrow", width: 20, log: log)
                    stackItem("wide", width: 80, log: log)
                }
            }
            #expect(origins == ["narrow": x, "wide": 0])
        }
    }

    @Test(arguments: [
        (LayoutDirection.leftToRight, CGFloat(0), CGFloat(0), CGFloat(80)),
        (LayoutDirection.rightToLeft, CGFloat(90), CGFloat(30), CGFloat(0)),
    ])
    func nestedStacks(direction: LayoutDirection, narrow: CGFloat, wide: CGFloat, side: CGFloat) {
        let origins = stackItemOrigins(direction) { log in
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    stackItem("narrow", width: 20, log: log)
                    stackItem("wide", width: 80, log: log)
                }
                stackItem("side", width: 30, log: log)
            }
        }
        #expect(origins == ["narrow": narrow, "wide": wide, "side": side])
    }
}
#endif
