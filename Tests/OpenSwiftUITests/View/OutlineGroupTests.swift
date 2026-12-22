//
//  OutlineGroupTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
#endif
@testable import OpenSwiftUI
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct OutlineGroupTests {
    private struct Item {
        let name: String
        var children: [Item]?
    }

    private let tree = [
        Item(name: "a", children: [
            Item(name: "b", children: [Item(name: "c", children: nil)]),
            Item(name: "d", children: nil),
        ]),
        Item(name: "e", children: []),
        Item(name: "f", children: nil),
    ]

    private func rows(_ data: [Item], expanded: Set<String>) -> [String] {
        OutlineNode.visible(in: data, id: \.name, children: \.children, expanded: expanded)
            .map { "\($0.depth)\($0.id)\($0.isBranch ? "+" : "")" }
    }

    @Test
    func childrenStayHiddenUntilEveryAncestorIsExpanded() {
        #expect(rows(tree, expanded: []) == ["0a+", "0e+", "0f"])
        #expect(rows(tree, expanded: ["b"]) == ["0a+", "0e+", "0f"])
        #expect(rows(tree, expanded: ["a"]) == ["0a+", "1b+", "1d", "0e+", "0f"])
        #expect(rows(tree, expanded: ["a", "b"]) == ["0a+", "1b+", "2c", "1d", "0e+", "0f"])
    }

    @Test
    func expansionFollowsTheIDWhenTheDataChanges() {
        var changed = tree
        changed.insert(Item(name: "g", children: nil), at: 0)
        changed[2].children = [Item(name: "h", children: nil)]
        #expect(rows(changed, expanded: ["a", "e", "gone"]) == ["0g", "0a+", "1b+", "1d", "0e+", "1h", "0f"])
    }

    #if os(macOS)
    private struct Entry: Identifiable {
        let id: String
        let number: Int
        var children: [Entry]?
    }

    private final class TagLog {
        var tags: [Int?] = []
    }

    private struct TagRecorder: _VariadicView.UnaryViewRoot {
        let log: TagLog

        func body(children: _VariadicView.Children) -> some View {
            log.tags = children.map { child in
                if case let .tagged(tag) = child[TagValueTraitKey<Int>.self] { tag } else { nil }
            }
            return VStack {
                ForEach(children) { $0 }
            }
        }
    }

    @Test
    @MainActor
    func rowTraitsReachTheEnclosingList() {
        let log = TagLog()
        let entries = [Entry(id: "a", number: 1, children: nil), Entry(id: "b", number: 2, children: [])]
        let view = _VariadicView.Tree(TagRecorder(log: log)) {
            OutlineGroup(entries, children: \.children) { entry in
                Text(entry.id).tag(entry.number)
            }
        }
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view)
        host.frame = frame
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        #expect(log.tags == [1, 2])
    }
    #endif
}
