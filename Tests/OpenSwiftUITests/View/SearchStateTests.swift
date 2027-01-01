//
//  SearchStateTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc), .disabled(if: attributeGraphVendor == .oag))
struct SearchStateTests {
    private final class Search {
        var text: String
        var isPresented: Bool
        var isSearching: Bool?
        var dismiss: DismissSearchAction?
        var written: [String] = []

        init(text: String = "", isPresented: Bool = false) {
            self.text = text
            self.isPresented = isPresented
        }

        var textBinding: Binding<String> {
            Binding(get: { self.text }, set: {
                self.text = $0
                self.written.append("text")
            })
        }

        var isPresentedBinding: Binding<Bool> {
            Binding(get: { self.isPresented }, set: {
                self.isPresented = $0
                self.written.append("isPresented")
            })
        }

        var modifier: SearchStateModifier {
            SearchStateModifier(text: textBinding, isPresented: isPresentedBinding)
        }
    }

    private struct Reader: View {
        let search: Search
        @Environment(\.isSearching) private var isSearching
        @Environment(\.dismissSearch) private var dismissSearch

        var body: some View {
            search.isSearching = isSearching
            search.dismiss = dismissSearch
            return Color.clear
        }
    }

    private func host<V: View>(_ view: V) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let host = NSHostingView(rootView: view)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
    }

    @Test(arguments: [("", false, false), ("a", false, true), ("", true, true)])
    func searchingGoesOnWhilePresentedOrTyped(text: String, isPresented: Bool, expected: Bool) {
        let search = Search(text: text, isPresented: isPresented)
        host(Reader(search: search).modifier(search.modifier))
        #expect(search.isSearching == expected)
    }

    private struct DismissOnly: View {
        let passes: Passes
        @Environment(\.dismissSearch) private var dismissSearch

        var body: some View {
            passes.count += 1
            return Color.clear
        }
    }

    private final class Passes {
        var count = 0
    }

    // A new action on each letter would republish the toolbar items of the content.
    @Test
    func typingLeavesTheActionAsItWas() {
        let search = Search(text: "a")
        let passes = Passes()
        func makeView() -> some View {
            DismissOnly(passes: passes).modifier(search.modifier)
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let host = NSHostingView(rootView: makeView())
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let first = passes.count
        search.text = "ab"
        host.rootView = makeView()
        host.layoutSubtreeIfNeeded()
        #expect(passes.count == first)
    }

    @Test
    func dismissingEmptiesTheFieldAndEndsThePresentation() throws {
        let search = Search(text: "serif", isPresented: true)
        host(Reader(search: search).modifier(search.modifier))
        try #require(search.dismiss)()
        #expect(search.text == "")
        #expect(search.isPresented == false)
        #expect(search.written == ["isPresented", "text"])
    }

    @Test
    func outsideASearchThereIsNothingToDismiss() throws {
        let search = Search(text: "kept")
        host(Reader(search: search))
        #expect(search.isSearching == false)
        try #require(search.dismiss)()
        #expect(search.text == "kept")
    }

    @Test
    func dismissingWithoutASearchWritesNothing() throws {
        let search = Search()
        host(Reader(search: search).modifier(search.modifier))
        try #require(search.dismiss)()
        #expect(search.written.isEmpty)
    }

    @Test
    func searchableContentSeesTheSearch() throws {
        let search = Search(text: "serif")
        host(Reader(search: search).searchable(text: search.textBinding, prompt: "Find"))
        #expect(search.isSearching == true)
        try #require(search.dismiss)()
        #expect(search.text == "")
    }
}
#endif
