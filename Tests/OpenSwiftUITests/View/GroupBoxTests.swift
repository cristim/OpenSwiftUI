#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private final class MarkerView: NSView {
    var id = 0
}

private struct Marker: NSViewRepresentable {
    let id: Int

    func makeNSView(context: Context) -> MarkerView {
        let view = MarkerView(frame: .zero)
        view.id = id
        return view
    }

    func updateNSView(_ view: MarkerView, context: Context) {}
}

@MainActor
private func mark(_ id: Int) -> some View {
    Marker(id: id).frame(width: 20, height: 20)
}

private struct Tagged: GroupBoxStyle {
    let tag: Int

    func makeBody(configuration: Configuration) -> some View {
        VStack {
            mark(tag)
            GroupBox(configuration)
        }
    }
}

private struct Rewrapping: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack {
            mark(9)
            GroupBox { configuration.content }
        }
    }
}

@MainActor
private func markers(in view: NSView) -> [MarkerView] {
    ((view as? MarkerView).map { [$0] } ?? []) + view.subviews.flatMap { markers(in: $0) }
}

@MainActor
private func shownMarkers(_ content: some View, count: Int) -> [Int] {
    let frame = CGRect(x: 0, y: 0, width: 300, height: 400)
    let host = NSHostingView(rootView: content)
    host.frame = frame
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }

    let end = Date().addingTimeInterval(3)
    while markers(in: host).count < count && Date() < end {
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    }
    return markers(in: host).map(\.id).sorted()
}

@MainActor
struct GroupBoxTests {
    @Test
    func defaultStyleShowsLabelAndContent() {
        let box = GroupBox { mark(1) } label: { mark(2) }
        #expect(shownMarkers(box, count: 2) == [1, 2])
    }

    @Test
    func customStyleAppliesOnceAndFallsBackToTheDefault() {
        let box = GroupBox { mark(1) } label: { mark(2) }.groupBoxStyle(Tagged(tag: 3))
        #expect(shownMarkers(box, count: 3) == [1, 2, 3])
    }

    @Test
    func innerStyleWinsForANestedBox() {
        let box = GroupBox {
            GroupBox { mark(1) }.groupBoxStyle(Tagged(tag: 4))
        }
        .groupBoxStyle(Tagged(tag: 3))
        #expect(shownMarkers(box, count: 3) == [1, 3, 4])
    }

    @Test
    func styleThatBuildsANewBoxDoesNotRecurse() {
        let box = GroupBox { mark(1) }.groupBoxStyle(Rewrapping())
        #expect(shownMarkers(box, count: 2) == [1, 9])
    }

    @Test
    func emptyViewLabelTakesNoSpace() {
        let unlabeled = NSHostingView(rootView: GroupBox { Color.red.frame(width: 20, height: 20) })
        let empty = NSHostingView(rootView: GroupBox {
            Color.red.frame(width: 20, height: 20)
        } label: {
            EmptyView()
        })
        #expect(unlabeled.intrinsicContentSize == CGSize(width: 30, height: 30))
        #expect(empty.intrinsicContentSize == CGSize(width: 30, height: 30))
    }

    @Test
    func labeledContentTitleInitializerShowsContent() {
        let title = "Title"
        #expect(shownMarkers(LabeledContent(title) { mark(1) }, count: 1) == [1])
    }
}
#endif
