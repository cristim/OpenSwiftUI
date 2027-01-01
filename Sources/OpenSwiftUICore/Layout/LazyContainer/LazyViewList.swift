// Copyright (C) 2026 Lubos Dolezel

package import OpenAttributeGraphShims

// MARK: - LazyViewList

/// Some of the views of a list, with the identities and traits they have there.
package struct LazyViewList: ViewList {
    let base: any ViewList
    private let sublists: [Sublist]
    /// The indices in the base list of the views of this one, in order.
    package let indices: [Int]
    /// Whether each sublist has no view in sight.
    package let isAway: [Bool]

    /// Views that the base list only makes together with others bring these along.
    package init(base: any ViewList, list: Attribute<any ViewList>?, indices wanted: some Sequence<Int>, inSight: Set<Int>?) {
        var sublists: [Sublist] = []
        var indices: [Int] = []
        var isAway: [Bool] = []
        for index in Set(wanted).sorted() where index > (indices.last ?? -1) {
            var start = index
            base.applySublists(from: &start, list: list) { sublist in
                var sublist = sublist
                let first = index - sublist.start
                sublist.start = 0
                sublists.append(sublist)
                indices.append(contentsOf: first ..< first + sublist.count)
                isAway.append(inSight.map { inSight in !(first ..< first + sublist.count).contains(where: inSight.contains) } ?? false)
                return false
            }
        }
        self.base = base
        self.sublists = sublists
        self.indices = indices
        self.isAway = isAway
    }

    package var viewIdentities: [ID.Canonical] {
        sublists.flatMap { sublist in sublist.id.elementIDs(count: sublist.count).map(\.canonicalID) }
    }

    package func count(style: IteratorStyle) -> Int {
        sublists.reduce(0) { $0 + style.applyGranularity(to: $1.count) }
    }

    package func estimatedCount(style: IteratorStyle) -> Int { count(style: style) }

    package var traitKeys: ViewTraitKeys? { base.traitKeys }

    package var viewIDs: ID.Views? { nil }

    package var traits: ViewTraitCollection { base.traits }

    package func applyNodes(
        from start: inout Int,
        style: IteratorStyle,
        list _: Attribute<any ViewList>?,
        transform: inout SublistTransform,
        to body: ApplyBody
    ) -> Bool {
        for var sublist in sublists {
            let count = style.applyGranularity(to: sublist.count)
            guard start < count else {
                start -= count
                continue
            }
            sublist.start = start
            guard body(&start, style, .sublist(sublist), &transform) else { return false }
            start = 0
        }
        return true
    }

    package func edit(forID id: ID, since transaction: TransactionID) -> Edit? {
        base.edit(forID: id, since: transaction)
    }

    package func firstOffset<OtherID>(forID _: OtherID, style _: IteratorStyle) -> Int? where OtherID: Hashable {
        nil
    }
}

// MARK: - LazyLayout

/// A layout that has only the children which its state asks for.
package protocol LazyLayout: Layout {
    var state: LazyContainerState { get }
    /// Changes whenever the state asks for more children.
    var revision: Int { get }
    /// Whether there is no visible area to go by, so that all children are made.
    var makesAll: Bool { get }
}

extension LazyLayout {
    package static func makeLazyLayoutView(
        root: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: (_Graph, _ViewInputs) -> _ViewListOutputs
    ) -> _ViewOutputs {
        var root = root
        var inputs = inputs
        let properties = prepareLayoutView(root: &root, inputs: &inputs)
        let base = body(_Graph(), inputs).makeAttribute(viewInputs: inputs)
        return makeDynamicView(
            root: root,
            inputs: inputs,
            properties: properties,
            list: Attribute(LazyViewListFilter(layout: root.value, base: base)),
            lazyState: root[\.state].value
        )
    }
}

private struct LazyViewListFilter<L: LazyLayout>: StatefulRule, AsyncAttribute {
    @Attribute var layout: L
    @Attribute var base: any ViewList
    /// The views made so far. They stay, so that they keep their state when they scroll away and come back.
    var made: Set<ViewList.ID.Canonical> = []

    init(layout: Attribute<L>, base: Attribute<any ViewList>) {
        self._layout = layout
        self._base = base
    }

    typealias Value = any ViewList

    mutating func updateValue() {
        let state = layout.state
        let (list, isChanged) = $base.changedValue()
        guard !layout.makesAll else {
            state.listChanged(to: list, made: nil)
            value = list
            return
        }
        if isChanged || !hasValue {
            // Two ForEach with the same data have the same identities here; that only makes some views early.
            let indices = made.isEmpty ? [] : list.allViewIDs.enumerated().filter { made.contains($0.element.canonicalID) }.map(\.offset)
            state.listChanged(to: list, made: indices)
        }
        let lazy = LazyViewList(base: list, list: $base, indices: state.childrenToMake, inSight: state.inSight)
        made = Set(lazy.viewIdentities)
        state.made = lazy.indices
        value = lazy
    }
}
