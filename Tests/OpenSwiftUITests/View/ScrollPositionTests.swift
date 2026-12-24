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

@MainActor
private func waitForScrollPosition(_ condition: () -> Bool) async throws {
    let deadline = Date(timeIntervalSinceNow: 5)
    while !condition(), Date() < deadline {
        try await Task.sleep(nanoseconds: 10_000_000)
    }
    #expect(condition())
}

/// Rows with their own IDs, which a test replaces.
private struct ChangingRows: View {
    @State var rows: [Int]
    let capture: (@escaping ([Int]) -> Void) -> Void

    var body: some View {
        let _ = capture { rows = $0 }
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                ForEach(rows, id: \.self) { _ in ScrollTestRow() }
            }
        }
    }
}

private final class ScrollCount: @unchecked Sendable {
    var value = 0
}

/// Rows which reorder by a state inside the content, so the scroll view is not updated.
private struct InnerRows: View {
    @State var rows: [Int]
    let capture: (@escaping ([Int]) -> Void) -> Void

    var body: some View {
        let _ = capture { rows = $0 }
        VStack(spacing: 0) {
            ForEach(rows, id: \.self) { _ in ScrollTestRow() }
        }
    }
}

private struct StatePosition: View {
    @State private var position = ScrollPosition(idType: Int.self)
    let capture: (_ read: @escaping () -> ScrollPosition, _ write: @escaping (ScrollPosition) -> Void) -> Void

    var body: some View {
        let _ = capture({ position }, { position = $0 })
        ScrollView(showsIndicators: false) { ScrollTestRows() }
            .scrollPosition($position)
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

    private func move(_ model: Model, _ change: (inout ScrollPosition) -> Void) {
        change(&model.position)
        model.refresh()
    }

    @Test
    func thePositionScrollsAtFirstAndWhenItChanges() async throws {
        let model = Model(ScrollPosition(id: 80, anchor: .top))
        try await withViewports(Positioned(model: model) { rows() }) { views in
            try await waitForScrollPosition { offset(views()[0]) == 1600 }
            move(model) { $0.scrollTo(edge: .top) }
            try await waitForScrollPosition { offset(views()[0]) == 0 }
            move(model) { $0.scrollTo(edge: .bottom) }
            try await waitForScrollPosition { offset(views()[0]) == 1900 }
            move(model) { $0.scrollTo(y: 130) }
            try await waitForScrollPosition { offset(views()[0]) == 130 }
            move(model) { $0.scrollTo(x: 10) }
            // Nothing to wait for: the offset must not change.
            try await settleScrollViews()
            #expect(offset(views()[0]) == 130)
            #expect(!model.position.isPositionedByUser)
        }
    }

    @Test
    func theAnchorOfTheModifierIsUsedForAnIDWithoutOne() async throws {
        let model = Model(ScrollPosition(id: 80))
        try await withViewports(Positioned(model: model, anchor: .center) { rows() }) { views in
            try await waitForScrollPosition { offset(views()[0]) == 1560 }
        }
    }

    @Test
    func theUserMovesThePosition() async throws {
        let model = Model(ScrollPosition(idType: Int.self))
        try await withViewports(Positioned(model: model) { rows() }) { views in
            #expect(!model.position.isPositionedByUser)
            let clip = views()[0].contentView
            clip.setBoundsOrigin(NSPoint(x: 0, y: 206))
            #expect(model.position.isPositionedByUser)
            #expect(model.position.viewID(type: Int.self) == 10)
            // The top-most visible row, however little of it shows.
            clip.setBoundsOrigin(NSPoint(x: 0, y: 216))
            #expect(model.position.viewID(type: Int.self) == 10)
            clip.setBoundsOrigin(NSPoint(x: 0, y: 220))
            #expect(model.position.viewID(type: Int.self) == 11)
            clip.setBoundsOrigin(NSPoint(x: 0, y: 216))
            model.refresh()
            try await settleScrollViews()
            #expect(offset(views()[0]) == 216)
            move(model) { $0.scrollTo(edge: .top) }
            try await waitForScrollPosition { offset(views()[0]) == 0 }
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
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 0, y: 190))
            #expect(model.position.viewID(type: Int.self) == 0)
        }
    }

    @Test
    func withoutAnIDTypeTheUserLeavesNoID() async throws {
        let model = Model(ScrollPosition())
        try await withViewports(Positioned(model: model) { rows() }) { views in
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 0, y: 200))
            #expect(model.position.isPositionedByUser)
            #expect(model.position.viewID == nil)
        }
    }

    @Test
    func theDefaultAnchorIsKeptUntilTheUserScrollsAway() async throws {
        let model = Model(ScrollPosition())
        try await withViewports(GrowingList(model: model)) { views in
            try await waitForScrollPosition { offset(views()[0]) == 300 }
            model.refresh()
            try await waitForScrollPosition { offset(views()[0]) == 400 }
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 0, y: 50))
            model.refresh()
            try await settleScrollViews()
            #expect(offset(views()[0]) == 50)
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 0, y: 500))
            model.refresh()
            try await waitForScrollPosition { offset(views()[0]) == 600 }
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
    func anInsertionAboveTheTargetKeepsItAtTheAnchor() async throws {
        var replace: ([Int]) -> Void = { _ in }
        let model = Model(ScrollPosition(id: 50, anchor: .top))
        let content = ChangingRows(rows: Array(0 ..< 100)) { replace = $0 }
        try await withViewports(Positioned(model: model) { content }) { views in
            try await waitForScrollPosition { offset(views()[0]) == 1000 }
            replace(Array(-5 ..< 100))
            try await waitForScrollPosition { offset(views()[0]) == 1100 }
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 0, y: 200))
            replace(Array(-10 ..< 100))
            try await settleScrollViews()
            #expect(offset(views()[0]) == 200)
        }
    }

    @Test
    func aMissingIDIsScrolledToWhenItsViewAppears() async throws {
        var replace: ([Int]) -> Void = { _ in }
        let model = Model(ScrollPosition(id: 30, anchor: .top))
        let content = ChangingRows(rows: Array(0 ..< 20)) { replace = $0 }
        try await withViewports(Positioned(model: model) { content }) { views in
            #expect(offset(views()[0]) == 0)
            replace(Array(0 ..< 50))
            try await waitForScrollPosition { offset(views()[0]) == 600 }
        }
    }

    @Test
    func theBottomEdgeFollowsTheContent() async throws {
        var replace: ([Int]) -> Void = { _ in }
        let model = Model(ScrollPosition(edge: .bottom))
        let content = ChangingRows(rows: Array(0 ..< 20)) { replace = $0 }
        try await withViewports(Positioned(model: model) { content }) { views in
            try await waitForScrollPosition { offset(views()[0]) == 300 }
            replace(Array(0 ..< 40))
            try await waitForScrollPosition { offset(views()[0]) == 700 }
        }
    }

    @Test
    func leadingAndTrailingEdgesAndTheLeadingMostView() async throws {
        let model = Model(ScrollPosition(idType: Int.self, edge: .trailing))
        let content = ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(Array(0 ..< 100), id: \.self) { _ in Color.red.frame(width: 20, height: 100) }
            }
        }
        try await withViewports(Positioned(model: model) { content }) { views in
            @MainActor func x() -> CGFloat { views()[0].contentView.bounds.origin.x }
            try await waitForScrollPosition { x() == 1900 }
            move(model) { $0.scrollTo(edge: .leading) }
            try await waitForScrollPosition { x() == 0 }
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 206, y: 0))
            #expect(model.position.viewID(type: Int.self) == 10)
        }
    }

    @Test
    func aPositionHeldInStateScrollsAndFollowsTheUser() async throws {
        var read: () -> ScrollPosition = { ScrollPosition() }
        var write: (ScrollPosition) -> Void = { _ in }
        try await withViewports(StatePosition { read = $0; write = $1 }) { views in
            write(ScrollPosition(id: 80, anchor: .top))
            try await waitForScrollPosition { offset(views()[0]) == 1600 }
            views()[0].contentView.setBoundsOrigin(NSPoint(x: 0, y: 200))
            try await waitForScrollPosition { read().isPositionedByUser }
            #expect(read().viewID(type: Int.self) == 10)
        }
    }

    @Test
    func aCenteredViewAtHalfAPointIsScrolledToOnce() async throws {
        let model = Model(ScrollPosition(idType: Int.self))
        let content = ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                ForEach(Array(0 ..< 100), id: \.self) { _ in Color.red.frame(width: 100, height: 21) }
            }
        }
        try await withViewports(Positioned(model: model) { content }) { views in
            let scrolls = ScrollCount()
            let token = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification, object: views()[0].contentView, queue: nil
            ) { _ in scrolls.value += 1 }
            defer { NotificationCenter.default.removeObserver(token) }

            // 210 + 10.5 - 50, rounded.
            move(model) { $0.scrollTo(id: 10, anchor: .center) }
            try await waitForScrollPosition { offset(views()[0]) == 171 }
            for _ in 0 ..< 5 {
                views()[0].needsLayout = true
                views()[0].layoutSubtreeIfNeeded()
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            #expect(scrolls.value == 1)
        }
    }

    @Test
    func aReorderByAnInnerStateKeepsTheTargetAtTheAnchor() async throws {
        var replace: ([Int]) -> Void = { _ in }
        let model = Model(ScrollPosition(id: 30, anchor: .top))
        let content = ScrollView(showsIndicators: false) {
            InnerRows(rows: Array(0 ..< 50)) { replace = $0 }
        }
        try await withViewports(Positioned(model: model) { content }) { views in
            try await waitForScrollPosition { offset(views()[0]) == 600 }
            var rows = Array(0 ..< 50)
            rows.remove(at: 30)
            rows.insert(30, at: 5)
            replace(rows)
            try await waitForScrollPosition { offset(views()[0]) == 100 }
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
