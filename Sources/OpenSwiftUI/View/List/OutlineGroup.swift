public import OpenSwiftUICore

// MARK: - OutlineGroup

/// A tree of data shown as a flat run of rows, one for each node whose
/// ancestors are all expanded.
///
/// A node whose children are `nil` is a leaf. An empty collection is a branch
/// with nothing in it.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct OutlineGroup<Data, ID, Parent, Leaf, Subgroup> where Data: RandomAccessCollection, ID: Hashable {
    private let data: Data
    private let id: KeyPath<Data.Element, ID>
    private let children: KeyPath<Data.Element, Data?>
    private let content: (Data.Element) -> Leaf
    @State private var expanded: Set<ID> = []
}

@available(*, unavailable)
extension OutlineGroup: Sendable {}

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension OutlineGroup where ID == Data.Element.ID, Parent: View, Parent == Leaf,
    Subgroup == DisclosureGroup<Parent, OutlineSubgroupChildren>, Data.Element: Identifiable {
    nonisolated public init<DataElement>(
        _ data: Data,
        children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement: Identifiable, DataElement == Data.Element {
        self.data = data
        self.id = \Data.Element.id
        self.children = children
        self.content = content
    }
}

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension OutlineGroup: View where Parent: View, Leaf: View, Subgroup: View {
    // Not nested DisclosureGroups: a list would show a whole subtree as one row.
    @MainActor
    @preconcurrency
    public var body: some View {
        ForEach(OutlineNode.visible(in: data, id: id, children: children, expanded: expanded)) { node in
            content(node.element)
                .padding(.leading, CGFloat(node.depth) * 16 + 20)
                .overlay(chevron(node), alignment: .leading)
        }
    }

    // An overlay, not a stack around the row: a stack would hide the row's
    // traits, such as its tag, from the list.
    @MainActor
    @ViewBuilder
    private func chevron(_ node: OutlineNode<Data.Element, ID>) -> some View {
        if node.isBranch {
            _DisclosureIndicator()
                .rotationEffect(.degrees(expanded.contains(node.id) ? 90 : 0))
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
                .onTapGesture { expanded.formSymmetricDifference([node.id]) }
                .padding(.leading, CGFloat(node.depth) * 16)
        }
    }
}

// MARK: - OutlineSubgroupChildren

/// The type that stands for the children of a branch in the type of an
/// ``OutlineGroup``. No value of it is ever created.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct OutlineSubgroupChildren: View, PrimitiveView {
    public typealias Body = Never
}

@available(*, unavailable)
extension OutlineSubgroupChildren: Sendable {}

// MARK: - List

#if os(macOS)
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension List where SelectionValue == Never {
    @MainActor
    @preconcurrency
    public init<Data, RowContent>(
        _ data: Data,
        children: KeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == OutlineGroup<Data, Data.Element.ID, RowContent, RowContent,
        DisclosureGroup<RowContent, OutlineSubgroupChildren>>,
        Data: RandomAccessCollection, RowContent: View, Data.Element: Identifiable {
        self.init(selection: nil as Binding<Set<Never>>?) {
            OutlineGroup(data, children: children, content: rowContent)
        }
    }
}
#endif

// MARK: - Rows

struct OutlineNode<Element, ID: Hashable>: Identifiable {
    let id: ID
    let element: Element
    let depth: Int
    let isBranch: Bool

    static func visible<Data: RandomAccessCollection>(
        in data: Data,
        id: KeyPath<Element, ID>,
        children: KeyPath<Element, Data?>,
        expanded: Set<ID>,
        depth: Int = 0
    ) -> [OutlineNode] where Data.Element == Element {
        data.flatMap { element -> [OutlineNode] in
            let branch = element[keyPath: children]
            let node = OutlineNode(id: element[keyPath: id], element: element, depth: depth, isBranch: branch != nil)
            guard let branch, expanded.contains(node.id) else { return [node] }
            return [node] + visible(in: branch, id: id, children: children, expanded: expanded, depth: depth + 1)
        }
    }
}
