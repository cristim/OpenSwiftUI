// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
#if OPENSWIFTUI_OPENCOMBINE
import OpenCombine
#else
import Combine
#endif
import OpenSwiftUI
import Testing

@MainActor
private final class Record {
    var made: Set<Int> = []
    /// A number for each state that a cell got.
    var states: [Int: Set<Int>] = [:]
    var stateCount = 0
    var objects: [Int: Set<UUID>] = [:]
    var events: [(appears: Bool, index: Int)] = []
    var started: [Int] = []
    var cancelled: [Int] = []

    /// The cells that left and came since the last call. After scrolling, those that leave are told first; among each
    /// the order is open, and so it is between them after the list has changed.
    func takeChanges(leavingFirst: Bool = true) -> Changes {
        defer { events = [] }
        #expect(!leavingFirst || events.drop { !$0.appears }.allSatisfy(\.appears))
        return Changes(
            gone: events.filter { !$0.appears }.map(\.index).sorted(),
            came: events.filter(\.appears).map(\.index).sorted()
        )
    }

    func run(_ index: Int) async {
        started.append(index)
        do {
            try await Task.sleep(nanoseconds: 60_000_000_000)
        } catch {
            cancelled.append(index)
        }
    }

    /// The cells made since the last call.
    func takeMade() -> [Int] {
        defer { made = [] }
        return made.sorted()
    }
}

private struct Changes: Equatable {
    var gone: [Int] = []
    var came: [Int] = []
}

private final class CellObject: ObservableObject {
    let id = UUID()
}

private struct Cell: View {
    let index: Int
    let record: Record
    var width: CGFloat? = nil
    var height: CGFloat = 40
    @State var state: Int?
    @StateObject var object = CellObject()

    var body: some View {
        record.made.insert(index)
        return Color.red.frame(width: width, height: height).onAppear {
            record.events.append((true, index))
            record.objects[index, default: []].insert(object.id)
            guard state == nil else { return }
            record.stateCount += 1
            state = record.stateCount
            record.states[index, default: []].insert(record.stateCount)
        }.onDisappear {
            record.events.append((false, index))
        }
    }
}

private final class Model: ObservableObject {
    @Published var ids = Array(0 ..< 268)
    @Published var columns = 3
    @Published var target: Int?
    var anchor: UnitPoint?
}

@MainActor
private final class Window {
    let window: NSWindow
    let host: NSView
    let scrollView: NSScrollView

    init(_ content: some View, width: CGFloat = 400, height: CGFloat = 500) throws {
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: content)
        host.frame = frame
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        var pending = [host], found: NSScrollView?
        while found == nil, let view = pending.popLast() {
            found = view as? NSScrollView
            pending.append(contentsOf: view.subviews)
        }
        scrollView = try #require(found)
        settle()
    }

    func settle() {
        for _ in 0 ..< 10 {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.layoutSubtreeIfNeeded()
        }
    }

    func scroll(x: CGFloat = 0, y: CGFloat = 0) {
        scrollView.contentView.scroll(to: CGPoint(x: x, y: y))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        settle()
    }

    func resize(height: CGFloat) {
        window.setContentSize(CGSize(width: host.frame.width, height: height))
        host.frame.size.height = height
        settle()
    }

    var contentSize: CGSize { scrollView.documentView?.frame.size ?? .zero }
    var offset: CGPoint { scrollView.contentView.bounds.origin }
}

private func columns(_ count: Int) -> [GridItem] {
    Array(repeating: GridItem(.fixed(100), spacing: 10), count: count)
}

/// SwiftUI on macOS 26.7.3 makes the same cells, except that it does not always make the line after the visible ones.
@MainActor
@Suite(.serialized)
struct LazyContainerTests {
    @Test
    func stackMakesVisibleRowsAndOneMore() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record) } }
        })
        #expect(record.takeMade() == Array(0 ..< 11))
        #expect(window.contentSize.height == 13390)
        window.scroll(y: 60)
        #expect(record.takeMade() == Array(11 ..< 13))
        window.scroll(y: 2000)
        #expect(record.takeMade() == Array(40 ..< 51))
        window.scroll(y: 12890)
        #expect(record.takeMade() == Array(258 ..< 268))
        window.scroll()
        #expect(record.takeMade() == [])
        #expect(window.contentSize.height == 13390)
    }

    @Test
    func gridMakesVisibleLinesAndOneMore() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVGrid(columns: columns(3), spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record) } }
        })
        #expect(record.takeMade() == Array(0 ..< 33))
        #expect(window.contentSize.height == 4490)
        window.scroll(y: 2000)
        #expect(record.takeMade() == Array(120 ..< 153))
        window.scroll(y: 3990)
        #expect(record.takeMade() == Array(240 ..< 268))
    }

    @Test(arguments: [LayoutDirection.leftToRight, .rightToLeft])
    func horizontalStack(direction: LayoutDirection) throws {
        let record = Record()
        let window = try Window(ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record, width: 40) } }
        }.environment(\.layoutDirection, direction))
        window.scroll(x: direction == .leftToRight ? 0 : 12990)
        let made = record.takeMade()
        #expect(made.prefix(9) == Array(0 ..< 9)[...])
        #expect(made.count < 30)
        #expect(window.contentSize.width == 13390)
    }

    @Test
    func containerBelowTheVisibleArea() throws {
        let record = Record()
        _ = try Window(ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Color.blue.frame(height: 3000)
                LazyVGrid(columns: columns(3), spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record) } }
            }
        })
        #expect(record.takeMade() == Array(0 ..< 6))
        #expect(record.takeChanges() == Changes())
    }

    @Test
    func listThatIsNewInEachUpdate() throws {
        struct Rows: View, Equatable {
            let record: Record
            nonisolated static func == (_: Self, _: Self) -> Bool { false }
            var body: some View {
                ForEach(Array((0 ..< 268).enumerated()), id: \.element) { Cell(index: $0.element, record: record) }
            }
        }
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVGrid(columns: columns(3), spacing: 10) { Rows(record: record) }
        })
        #expect(Set(0 ..< 30).isSubset(of: record.takeMade()))
        window.scroll(y: 2000)
        #expect(Set(120 ..< 150).isSubset(of: record.takeMade()))
    }

    @Test
    func largeFirstRowThenSmallOnes() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(0 ..< 268) { Cell(index: $0, record: record, height: $0 == 0 ? 300 : 20) }
            }
        })
        #expect(Set(0 ..< 11).isSubset(of: record.takeMade()))
        window.scroll(y: 300)
        #expect(Set(12 ..< 26).isSubset(of: record.takeMade()))
    }

    @Test
    func cellsKeepTheirState() throws {
        let record = Record(), model = Model()
        struct Content: View {
            @ObservedObject var model: Model
            let record: Record
            var body: some View {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: columns(model.columns), spacing: 10) {
                        ForEach(model.ids, id: \.self) { Cell(index: $0, record: record) }
                    }
                }
            }
        }
        let window = try Window(Content(model: model, record: record))
        window.scroll(y: 2000)
        window.scroll()
        #expect(record.states[0]?.count == 1)
        window.scroll(y: 2000)
        _ = record.takeMade()
        // Cells that exist are not made again under another index or in other columns.
        model.ids.removeFirst(30)
        window.settle()
        #expect(record.states[120]?.count == 1)
        model.columns = 2
        window.settle()
        #expect(record.states[120]?.count == 1)
        model.ids = Array(120 ..< 125)
        window.settle()
        #expect(window.contentSize.height == 500)
        #expect(record.states.filter { $0.value.count > 1 }.isEmpty)
    }

    @Test
    func newSpacing() throws {
        final class Spacing: ObservableObject { @Published var value: CGFloat = 10 }
        struct Content: View {
            @ObservedObject var spacing: Spacing
            let record: Record
            var body: some View {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: spacing.value) { ForEach(0 ..< 100) { Cell(index: $0, record: record) } }
                }
            }
        }
        let spacing = Spacing()
        let window = try Window(Content(spacing: spacing, record: Record()))
        #expect(window.contentSize.height == 4990)
        window.scroll(y: 2000)
        spacing.value = 4
        window.settle()
        #expect(window.contentSize.height == 4396)
    }

    @Test
    func equalIdentitiesInTwoForEach() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(0 ..< 5) { Cell(index: $0, record: record) }
                Divider()
                ForEach(0 ..< 5) { Cell(index: $0 + 100, record: record) }
            }
        }, height: 100)
        window.scroll(y: 160)
        window.scroll(y: 300)
        #expect(Set(Array(0 ..< 5) + Array(100 ..< 105)).isSubset(of: record.takeMade()))
        #expect((401 ... 402).contains(window.contentSize.height))
    }

    @Test(arguments: [nil, UnitPoint.top, .center])
    func scrollToCellThatDoesNotExist(anchor: UnitPoint?) async throws {
        struct Content: View {
            @ObservedObject var model: Model
            let record: Record
            var body: some View {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) { ForEach(model.ids, id: \.self) { Cell(index: $0, record: record) } }
                    }
                    .onChange(of: model.target) { target in
                        if let target { proxy.scrollTo(target, anchor: model.anchor) }
                    }
                }
            }
        }
        let record = Record(), model = Model()
        model.anchor = anchor
        let window = try Window(Content(model: model, record: record))
        model.target = 200
        // The reader scrolls from the main queue, which a nested run loop does not serve.
        try await settleScrollViews()
        window.settle()
        let expected: CGFloat = anchor == nil ? 9540 : anchor == .top ? 10000 : 9770
        #expect(window.offset.y == expected)
        #expect(record.takeMade().contains(200))
    }

    @Test
    func rowsThatScrollAwayDisappearAndComeBack() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record) } }
        })
        // The line made ahead has not appeared.
        #expect(record.takeMade() == Array(0 ..< 11))
        #expect(record.takeChanges() == Changes(came: Array(0 ..< 10)))
        window.scroll(y: 1)
        #expect(record.takeChanges() == Changes(came: [10]))
        window.scroll(y: 60)
        #expect(record.takeChanges() == Changes(gone: [0], came: [11]))
        window.scroll(y: 2000)
        #expect(record.takeChanges() == Changes(gone: Array(1 ..< 12), came: Array(40 ..< 50)))
        _ = record.takeMade()
        window.scroll()
        #expect(record.takeChanges() == Changes(gone: Array(40 ..< 50), came: Array(0 ..< 10)))
        #expect(record.takeMade() == [])
        #expect(record.states.values.allSatisfy { $0.count == 1 })
        #expect(record.objects.values.allSatisfy { $0.count == 1 })
        window.resize(height: 300)
        #expect(record.takeChanges() == Changes(gone: Array(6 ..< 10)))
        window.resize(height: 500)
        #expect(record.takeChanges() == Changes(came: Array(6 ..< 10)))
    }

    @Test
    func rowsThatAreAwayDoNotDisappearAgain() throws {
        final class Content: ObservableObject {
            @Published var ids = Array(0 ..< 268)
            @Published var isShown = true
        }
        struct Rows: View {
            @ObservedObject var content: Content
            let record: Record
            var body: some View {
                ScrollView(showsIndicators: false) {
                    if content.isShown {
                        LazyVStack(spacing: 10) { ForEach(content.ids, id: \.self) { Cell(index: $0, record: record) } }
                    }
                }
            }
        }
        let record = Record(), content = Content()
        let window = try Window(Rows(content: content, record: record))
        window.scroll(y: 2000)
        record.events = []
        content.ids.removeFirst(10)
        window.settle()
        #expect(record.takeChanges(leavingFirst: false) == Changes(gone: Array(40 ..< 50), came: Array(50 ..< 60)))
        content.isShown = false
        window.settle()
        #expect(record.takeChanges() == Changes(gone: Array(50 ..< 60)))
    }

    @Test
    func gridCellsThatScrollAwayDisappear() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVGrid(columns: columns(3), spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record) } }
        })
        record.events = []
        window.scroll(y: 2000)
        #expect(record.takeChanges() == Changes(gone: Array(0 ..< 30), came: Array(120 ..< 150)))
    }

    @Test
    func horizontalCellsThatScrollAwayDisappear() throws {
        let record = Record()
        let window = try Window(ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) { ForEach(0 ..< 268) { Cell(index: $0, record: record, width: 40) } }
        })
        record.events = []
        window.scroll(x: 2000)
        #expect(record.takeChanges() == Changes(gone: Array(0 ..< 8), came: Array(40 ..< 48)))
    }

    /// The outer container brings back the grid, not the cells that the grid itself holds away.
    @Test
    func nestedContainerKeepsItsCellsAway() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(0 ..< 20) { section in
                    LazyVGrid(columns: columns(3), spacing: 10) {
                        ForEach(section * 100 ..< section * 100 + 30) { Cell(index: $0, record: record) }
                    }
                }
            }
        })
        window.scroll(y: 450)
        window.scroll(y: 2000)
        record.events = []
        window.scroll(y: 450)
        #expect(record.events.filter { $0.appears && $0.index < 100 }.map(\.index).sorted() == [27, 28, 29])
    }

    @Test
    func rowsOfContainerThatLeavesAsAWholeStayUp() throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                LazyVStack(spacing: 10) { ForEach(0 ..< 2) { Cell(index: $0, record: record) } }
                Color.blue.frame(height: 3000)
            }
        })
        #expect(record.takeChanges() == Changes(came: [0, 1]))
        window.scroll(y: 2000)
        window.scroll()
        #expect(record.takeChanges() == Changes())
    }

    @Test
    func rowsHigherThanTheViewport() throws {
        let record = Record()
        _ = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) { ForEach(0 ..< 10) { Cell(index: $0, record: record, height: 600) } }
        })
        #expect(record.takeChanges() == Changes(came: [0]))
    }

    /// Such rows are the usual way to load more at an end.
    @Test
    func rowsWithoutHeightAtBothEnds() throws {
        let record = Record()
        func marker(_ index: Int) -> some View {
            Color.clear.frame(height: 0)
                .onAppear { record.events.append((true, index)) }
                .onDisappear { record.events.append((false, index)) }
        }
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                marker(-1)
                ForEach(0 ..< 100) { Cell(index: $0, record: record) }
                marker(1000)
            }
        })
        // The other rows have estimated places at first, so only the markers are looked at.
        func changes(of index: Int) -> [Bool] {
            record.events.filter { $0.index == index }.map(\.appears)
        }
        #expect(changes(of: -1) == [true])
        window.scroll(y: 3500)
        window.scroll(y: 3500)
        #expect(changes(of: -1) == [true, false])
        #expect(changes(of: 1000).last == true)
    }

    @Test
    func taskOfRowThatScrollsAwayIsCancelledAndStartedAgain() async throws {
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 10) {
                ForEach(0 ..< 268) { index in Color.red.frame(height: 40).task { await record.run(index) } }
            }
        })
        try await settleScrollViews()
        #expect(record.started.sorted() == Array(0 ..< 10))
        window.scroll(y: 2000)
        try await settleScrollViews()
        #expect(record.cancelled.sorted() == Array(0 ..< 10))
        record.started = []
        window.scroll()
        try await settleScrollViews()
        #expect(record.started.sorted() == Array(0 ..< 10))
    }

    /// A change of what is in sight must not keep the scroll view laying out, or such rows would never come to rest.
    @Test
    func rowsThatGrowOnAppearingComeToRest() throws {
        struct Growing: View {
            let index: Int
            let record: Record
            @State var isGrown = false
            var body: some View {
                Color.red.frame(height: isGrown ? 80 : 40)
                    .onAppear {
                        isGrown = true
                        record.events.append((true, index))
                    }
                    .onDisappear {
                        isGrown = false
                        record.events.append((false, index))
                    }
            }
        }
        let record = Record()
        let window = try Window(ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 10) { ForEach(0 ..< 268) { Growing(index: $0, record: record) } }
        })
        for offset: CGFloat in [100, 2000, 0] {
            record.events = []
            window.scroll(y: offset)
            window.settle()
            // Rows have left, and so have shrunk.
            #expect(record.events.contains { !$0.appears })
            record.events = []
            window.settle()
            #expect(record.events.isEmpty)
        }
    }

    @Test
    func withoutScrollViewEverythingIsMade() {
        let record = Record()
        let host = NSHostingView(rootView: LazyVStack { ForEach(0 ..< 50) { Cell(index: $0, record: record) } })
        host.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        host.layoutSubtreeIfNeeded()
        #expect(record.takeMade() == Array(0 ..< 50))
    }

    /// Like stacks, grids without a spacing keep the distances that their children prefer: none between texts.
    @Test
    func defaultSpacingOfGridLines() {
        func height(_ view: some View) -> CGFloat { NSHostingView(rootView: view).fittingSize.height }
        let columns = Array(repeating: GridItem(.fixed(50)), count: 2), text = Text("a").fixedSize()
        let color = Color.red.frame(width: 50, height: 20)
        #expect(height(LazyVGrid(columns: columns) { text; text; text; text }) == height(VStack { text; text }))
        #expect(height(LazyVGrid(columns: columns) { text; color; text; text }) == height(VStack { color; text }))
        #expect(height(LazyVGrid(columns: columns) { color; color; color; color }) == 48)
    }

    @Test
    func idealWidthIsThatOfTheFirstRow() {
        let host = NSHostingView(rootView: LazyVStack {
            Color.red.frame(width: 30, height: 20)
            Color.red.frame(width: 90, height: 20)
        }.fixedSize())
        #expect(host.fittingSize == CGSize(width: 30, height: 48))
    }
}
#endif
