// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private final class Model {
    var position: ScrollPosition
    var refresh: () -> Void = {}

    init(_ position: ScrollPosition) {
        self.position = position
    }
}

/// Owns the position, so that a change updates the view.
private struct Positioned<Content: View>: View {
    let model: Model
    var anchor: UnitPoint?
    @ViewBuilder var content: Content
    @State private var count = 0

    var body: some View {
        let _ = count
        let _ = model.refresh = { count += 1 }
        content.scrollPosition(
            Binding(get: { model.position }, set: { model.position = $0 }),
            anchor: anchor
        )
    }
}

private struct GrowingList: View {
    let model: Model
    @State private var rows = 20

    var body: some View {
        let _ = model.refresh = { rows += 5 }
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                ForEach(Array(0 ..< rows), id: \.self) { _ in ScrollTestRow() }
            }
        }
        .defaultScrollAnchor(.bottom)
    }
}

@MainActor
@Suite(.serialized)
struct ScrollPositionTests {
    private func rows() -> some View {
        ScrollView(showsIndicators: false) { ScrollTestRows() }
    }

    private func offset(_ view: NSScrollView) -> CGFloat { view.contentView.bounds.origin.y }

    private func move(_ model: Model, _ change: (inout ScrollPosition) -> Void) async throws {
        change(&model.position)
        model.refresh()
        try await settleScrollViews()
    }

    @Test
    func thePositionScrollsAtFirstAndWhenItChanges() async throws {
        let model = Model(ScrollPosition(id: 80, anchor: .top))
        try await withViewports(Positioned(model: model) { rows() }) { views in
            #expect(offset(views()[0]) == 1600)
            try await move(model) { $0.scrollTo(edge: .top) }
            #expect(offset(views()[0]) == 0)
            try await move(model) { $0.scrollTo(edge: .bottom) }
            #expect(offset(views()[0]) == 1900)
            try await move(model) { $0.scrollTo(y: 130) }
            #expect(offset(views()[0]) == 130)
            try await move(model) { $0.scrollTo(x: 10) }
            #expect(offset(views()[0]) == 130)
            #expect(!model.position.isPositionedByUser)
        }
    }

    @Test
    func theAnchorOfTheModifierIsUsedForAnIDWithoutOne() async throws {
        let model = Model(ScrollPosition(id: 80))
        try await withViewports(Positioned(model: model, anchor: .center) { rows() }) { views in
            #expect(offset(views()[0]) == 1560)
        }
    }

    @Test
    func theUserMovesThePosition() async throws {
        let model = Model(ScrollPosition(idType: Int.self))
        try await withViewports(Positioned(model: model) { rows() }) { views in
            #expect(!model.position.isPositionedByUser)
            let clip = views()[0].contentView
            clip.scroll(to: NSPoint(x: 0, y: 206))
            #expect(model.position.isPositionedByUser)
            #expect(model.position.viewID(type: Int.self) == 10)
            // The top-most visible row, however little of it shows.
            clip.scroll(to: NSPoint(x: 0, y: 216))
            #expect(model.position.viewID(type: Int.self) == 10)
            clip.scroll(to: NSPoint(x: 0, y: 220))
            #expect(model.position.viewID(type: Int.self) == 11)
            clip.scroll(to: NSPoint(x: 0, y: 216))
            model.refresh()
            try await settleScrollViews()
            #expect(offset(views()[0]) == 216)
            try await move(model) { $0.scrollTo(edge: .top) }
            #expect(offset(views()[0]) == 0)
            #expect(!model.position.isPositionedByUser)
        }
    }

    @Test
    func aTallRowStaysTheTopOneWhileItShows() async throws {
        let model = Model(ScrollPosition(idType: Int.self))
        let content = ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                ForEach([0, 1, 2], id: \.self) { row in
                    Color.red.frame(width: 100, height: row == 1 ? 20 : 200)
                }
            }
        }
        try await withViewports(Positioned(model: model) { content }) { views in
            views()[0].contentView.scroll(to: NSPoint(x: 0, y: 190))
            #expect(model.position.viewID(type: Int.self) == 0)
        }
    }

    @Test
    func withoutAnIDTypeTheUserLeavesNoID() async throws {
        let model = Model(ScrollPosition())
        try await withViewports(Positioned(model: model) { rows() }) { views in
            views()[0].contentView.scroll(to: NSPoint(x: 0, y: 200))
            #expect(model.position.isPositionedByUser)
            #expect(model.position.viewID == nil)
        }
    }

    @Test
    func theDefaultAnchorIsKeptUntilTheUserScrollsAway() async throws {
        let model = Model(ScrollPosition())
        try await withViewports(GrowingList(model: model)) { views in
            #expect(offset(views()[0]) == 300)
            model.refresh()
            try await settleScrollViews()
            #expect(offset(views()[0]) == 400)
            views()[0].contentView.scroll(to: NSPoint(x: 0, y: 50))
            model.refresh()
            try await settleScrollViews()
            #expect(offset(views()[0]) == 50)
            views()[0].contentView.scroll(to: NSPoint(x: 0, y: 500))
            model.refresh()
            try await settleScrollViews()
            #expect(offset(views()[0]) == 600)
        }
    }

    @Test
    func smallContentIsAlignedToTheDefaultAnchor() async throws {
        let content = ScrollView(showsIndicators: false) { ScrollTestRow() }
        for (anchor, y) in [(UnitPoint.bottom, 80), (.center, 40), (.top, 0)] as [(UnitPoint, CGFloat)] {
            try await withViewports(content.defaultScrollAnchor(anchor)) { views in
                #expect(views()[0].documentView?.subviews.first?.frame.origin.y == y)
            }
        }
    }

    @Test
    func aNestedScrollViewDoesNotGetTheDefaultAnchor() async throws {
        let content = ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                rows().frame(height: 80)
                ScrollTestRows()
            }
        }
        try await withViewports(content.defaultScrollAnchor(.bottom)) { views in
            let views = views()
            #expect(offset(views[0]) == 1980)
            #expect(offset(views[1]) == 0)
        }
    }

    @Test
    func thePositionTellsWhatWasAskedFor() {
        var position = ScrollPosition(point: CGPoint(x: 1, y: 2))
        #expect(position.point == CGPoint(x: 1, y: 2))
        position.scrollTo(y: 3)
        #expect(position.point == nil)
        #expect(position.x == nil)
        #expect(position.y == 3)
        position.scrollTo(edge: .leading)
        #expect(position.edge == .leading)
        #expect(position.y == nil)
        position.scrollTo(id: "a", anchor: .top)
        #expect(position.viewID(type: String.self) == "a")
        #expect(position.viewID(type: Int.self) == nil)
        #expect(position == {
            var other = ScrollPosition(idType: Never.self)
            other.scrollTo(id: "a", anchor: .top)
            return other
        }())
        #expect(ScrollPosition(id: 1) != ScrollPosition(id: 2))

        position = ScrollPosition(point: CGPoint(x: 1, y: 2))
        position.isPositionedByUser = true
        #expect(position.isPositionedByUser)
        #expect(position.point == nil)

        position = ScrollPosition(id: 3)
        position.isPositionedByUser = true
        #expect(position.viewID(type: Int.self) == 3)
        #expect(position != ScrollPosition(id: 3))
        position.isPositionedByUser = false
        #expect(position == ScrollPosition(id: 3))
    }
}
#endif
