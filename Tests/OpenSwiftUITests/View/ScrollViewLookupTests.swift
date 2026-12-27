//
//  ScrollViewLookupTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

/// Holds its rows in the scrolled content, so a removal keeps its animation.
private struct RemovableRows: View {
    @State private var rows = Array(0 ..< 100)
    let capture: ScrollCapture

    var body: some View {
        let _ = capture.onAction {
            withAnimation(.linear(duration: 10)) {
                rows.removeAll { $0 == 50 }
            }
        }
        VStack(spacing: 0) {
            ForEach(rows, id: \.self) { _ in ScrollTestRow().transition(.opacity) }
        }
    }
}

private struct ImmediateRemovableRows: View {
    @State private var rows = Array(0 ..< 100)
    let capture: ScrollCapture

    var body: some View {
        let _ = capture.onAction {
            rows.removeAll { $0 == 50 }
        }
        VStack(spacing: 0) {
            ForEach(rows, id: \.self) { _ in ScrollTestRow() }
        }
    }
}

private struct LateScrollView: View {
    @State private var isShown = false
    let capture: ScrollCapture

    var body: some View {
        ScrollViewReader { proxy in
            let _ = capture.onAction {
                isShown = true
                proxy.scrollTo(30, anchor: .top)
            }
            VStack {
                if isShown {
                    ScrollView(showsIndicators: false) { ScrollTestRows() }
                }
            }
        }
    }
}

@MainActor
@Suite(.serialized, .tags(.aigc))
struct ScrollViewLookupTests {
    @Test
    func constantRangeRowsWithoutIDAreNotFound() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(5 ..< 10) { _ in Color.red.frame(width: 100, height: 50) }
                    ScrollTestRow().id("end")
                }
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo("end", anchor: .bottom)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 170)
            capture.proxy?.scrollTo(7, anchor: .top)
            capture.proxy?.scrollTo(0, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 170)
        }
    }

    @Test
    func explicitIDWinsOverEarlierConstantRange() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        ForEach(0 ..< 20) { _ in ScrollTestRow() }
                    }
                }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        Color.red.frame(width: 100, height: 200)
                        ScrollTestRow().id(7)
                        Color.red.frame(width: 100, height: 200)
                    }
                }
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(7, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 0)
            #expect(views()[1].contentView.bounds.origin.y == 200)
        }
    }

    @Test
    func outerReaderScrollsViewsOfNestedReader() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollViewReader { _ in
                ScrollView(showsIndicators: false) { ScrollTestRows() }
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(80, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 1600)
        }
    }

    @Test
    func removedRowInTransitionIsNotATarget() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(showsIndicators: false) { RemovableRows(capture: capture) })
        }
        try await withViewports(content) { views in
            capture.action()
            try await settleScrollViews()
            capture.proxy?.scrollTo(50, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 0)
        }
    }

    @Test
    func removingRowPreservesOffsetWithoutIndicators() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(showsIndicators: false) { ImmediateRemovableRows(capture: capture) })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(10, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 200)
            capture.action()
            capture.proxy?.scrollTo(50, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.subviews.first?.frame.height == 1980)
            #expect(views()[0].contentView.bounds.origin.y == 200)
        }
    }

    @Test
    func reachesScrollViewCreatedByTheSameAction() async throws {
        let capture = ScrollCapture()
        try await withViewports(LateScrollView(capture: capture)) { views in
            #expect(views().isEmpty)
            capture.action()
            try await settleScrollViews()
            #expect(views().first?.contentView.bounds.origin.y == 600)
        }
    }

    @Test
    func dynamicStackWithChildEnvironmentInsideForEachDoesNotCrash() async throws {
        let capture = ScrollCapture()
        let content = ScrollViewReader { proxy in
            capture(proxy, ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(0 ..< 2, id: \.self) { outer in
                        ZStack {
                            ForEach(0 ..< 2, id: \.self) { inner in
                                ScrollTestRow().id(outer * 10 + inner)
                            }
                        }
                        .environment(\.isEnabled, true)
                    }
                }
            })
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(11, anchor: .top)
            try await settleScrollViews()
            #expect(views().count == 1)
        }

        let standalone = VStack(spacing: 0) {
            ForEach(0 ..< 2, id: \.self) { _ in
                ZStack {
                    ForEach(0 ..< 2, id: \.self) { _ in
                        ScrollTestRow()
                    }
                }
                .environment(\.isEnabled, true)
            }
        }
        try await withViewports(standalone) { views in
            #expect(views().isEmpty)
        }
    }

    @Test
    func siblingReadersInsideOneScrollViewTargetTheirOwnRows() async throws {
        let capture = ScrollCapture()
        let content = ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                ScrollViewReader { _ in
                    VStack(spacing: 0) {
                        ForEach(0 ..< 20) { index in ScrollTestRow().id(index) }
                    }
                }
                ScrollViewReader { proxy in
                    capture(proxy, VStack(spacing: 0) {
                        ForEach(0 ..< 40) { index in ScrollTestRow().id(index) }
                    })
                }
            }
        }
        try await withViewports(content) { views in
            capture.proxy?.scrollTo(5, anchor: .top)
            try await settleScrollViews()
            #expect(views()[0].contentView.bounds.origin.y == 500)
        }
    }
}
#endif
