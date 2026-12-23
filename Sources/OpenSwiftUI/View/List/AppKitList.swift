// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

/// A scrolling column of rows with optional single or multiple selection.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct List<SelectionValue: Hashable, Content: View>: View {
    @Environment(\.appKitListStyle) private var style
    private let selection: ListSelection<SelectionValue>
    private let content: Content

    private init(selection: ListSelection<SelectionValue>, content: Content) {
        self.selection = selection
        self.content = content
    }

    public init(selection: Binding<Set<SelectionValue>>?, @ViewBuilder content: () -> Content) {
        self.init(selection: selection.map(ListSelection.set) ?? .unselectable, content: content())
    }

    public init(selection: Binding<SelectionValue?>?, @ViewBuilder content: () -> Content) {
        self.init(selection: selection.map(ListSelection.optional) ?? .unselectable, content: content())
    }

    @available(OpenSwiftUI_v4_0, *)
    @_disfavoredOverload
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        self.init(selection: .required(selection), content: content())
    }

    @MainActor
    public var body: some View {
        if style.appearance == .bordered {
            // The padding keeps the rows and the platform viewport off the border.
            scroller
                .padding(1)
                .border(Color(NSColor.separatorColor), width: 1)
        } else {
            scroller
        }
    }

    @MainActor
    private var scroller: some View {
        ScrollView {
            if style.appearance == .sidebar {
                _VariadicView.Tree(SidebarListRoot(selection: selection)) { content }
            } else {
                _VariadicView.Tree(ListRoot(selection: selection)) { content }
            }
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
extension List where SelectionValue == Never {
    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.init(selection: .unselectable, content: content())
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ListRoot<Value: Hashable>: _VariadicView.UnaryViewRoot {
    let selection: ListSelection<Value>

    func body(children: _VariadicView.Children) -> some View {
        ListRows(selection: selection, children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct SidebarListRoot<Value: Hashable>: _VariadicView.UnaryViewRoot {
    static var _viewListOptions: Int { _ViewListInputs.Options.requiresNonEmptyGroupParent.rawValue }

    let selection: ListSelection<Value>

    func body(children: _VariadicView.Children) -> some View {
        ListRows(selection: selection, children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ListRows<Value: Hashable> {
    @Environment(\.defaultMinListRowHeight) private var minimumRowHeight
    @Environment(\.listAlternatesRows) private var alternatesRows
    @Environment(\.appKitListStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    @State private var anchor: Value?
    let selection: ListSelection<Value>
    let children: _VariadicView.Children

    nonisolated init(selection: ListSelection<Value>, children: _VariadicView.Children) {
        self.selection = selection
        self.children = children
    }

    private struct Row: Identifiable {
        struct ID: Hashable {
            let childID: AnyHashable
            let occurrence: Int
        }

        let id: ID
        let content: _VariadicView.Children.Element
        let selectionValue: Value?
        let index: Int
        let isSectionHeading: Bool
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ListRows: View {
    var body: some View {
        var occurrences: [AnyHashable: Int] = [:]
        let rows = children.enumerated().compactMap { index, child -> Row? in
            let isSectionHeading: Bool
            if style.appearance == .sidebar {
                if child[IsEmptyViewTraitKey.self] { return nil }
                if #available(OpenSwiftUI_v4_0, *) {
                    isSectionHeading = child[IsSectionHeaderTraitKey.self] || child[IsSectionFooterTraitKey.self]
                } else {
                    isSectionHeading = child[IsSectionFooterTraitKey.self]
                }
            } else {
                isSectionHeading = false
            }
            let value: Value?
            if isSectionHeading {
                value = nil
            } else {
                switch child[TagValueTraitKey<Value>.self] {
                case let .tagged(tag): value = tag
                case .untagged: value = child.id(as: Value.self)
                }
            }
            // Child IDs can repeat across separate section sublists.
            let childID = child.id
            let occurrence = occurrences[childID, default: 0]
            occurrences[childID] = occurrence + 1
            return Row(id: .init(childID: childID, occurrence: occurrence), content: child,
                       selectionValue: value, index: index, isSectionHeading: isSectionHeading)
        }
        VStack(alignment: .leading, spacing: style.appearance == .sidebar ? 2 : 0) {
            ForEach(rows) { row in
                if row.isSectionHeading {
                    row.content
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    selectableRow(row, rows: rows)
                }
            }
        }
        .padding(.horizontal, style.insetsRows ? 8 : 0)
        .padding(.vertical, style.appearance == .sidebar ? 6 : 0)
    }

    @ViewBuilder
    private func selectableRow(_ row: Row, rows: [Row]) -> some View {
        let selected = row.selectionValue.map { selection.contains($0) } ?? false
        let customBackground = row.content[ListRowBackgroundTraitKey.self]
        let background = rowBackground(selected: selected, index: row.index, hasCustom: customBackground != nil)
        let margin: CGFloat = style.insetsRows ? 8 : 0
        let view = separatedRow(row, content: tintedRowContent(row)
            .padding(row.content[ListRowInsetsTraitKey.self]
                ?? EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: margin))
            .frame(maxWidth: .infinity, minHeight: max(0, minimumRowHeight), alignment: .leading))
            .background(rowHighlight(background), alignment: .center)
            .background(customBackground, alignment: .center)
        if let value = row.selectionValue, selection.isSelectable, isEnabled {
            view.contentShape(Rectangle()).gesture(
                SingleTapGesture<MouseEvent>()
                    .repeatCount(1)
                    .category(.select)
                    .requiredTapCount(1)
                    .onEnded { event in
                        anchor = selection.click(
                            value, rows: rows.compactMap(\.selectionValue), anchor: anchor,
                            extending: event.modifiers.contains(.shift),
                            toggling: event.modifiers.contains(.command)
                        )
                    }
            )
        } else {
            view
        }
    }

    // The row keeps one structure with or without edges and tint, so a change keeps its state.
    @ViewBuilder
    private func separatedRow<Content: View>(_ row: Row, content: Content) -> some View {
        if #available(OpenSwiftUI_v4_0, *) {
            let separators = row.content[ListRowSeparatorTraitKey.self]
            let edges = (separators.top == .visible ? [VerticalEdge.top] : [])
                + (separators.bottom == .visible ? [.bottom] : [])
            ListRowSeparatorLayout(edges: edges) {
                content
                ForEach(edges, id: \.self) { _ in Color(NSColor.separatorColor) }
            }
        } else {
            content
        }
    }

    @ViewBuilder
    private func tintedRowContent(_ row: Row) -> some View {
        // Below macOS 12 the tint has no effect.
        if #available(OpenSwiftUI_v3_0, *) {
            let itemTint = row.content[ListItemTintTraitKey.self]
            // GUESS: all row content is tinted; Apple describes only the icons of labels in a sidebar.
            row.content.transformEnvironment(\.tint) { @Sendable tint in
                switch itemTint?.storage {
                case nil: break
                case let .fixed(color), let .preferred(color): tint = AnyShapeStyle(color)
                case .monochrome: tint = AnyShapeStyle(Color.primary)
                }
            }
        } else {
            row.content
        }
    }

    @ViewBuilder
    private func rowHighlight(_ color: Color) -> some View {
        if style.insetsRows {
            RoundedRectangle(cornerRadius: 6).fill(color)
        } else {
            color
        }
    }

    private func rowBackground(selected: Bool, index: Int, hasCustom: Bool) -> Color {
        if selected {
            return Color(NSColor.selectedContentBackgroundColor)
        }
        if !hasCustom, (alternatesRows ?? style.alternatesRows) == true {
            let palette: [NSColor]? = NSColor.alternatingContentBackgroundColors
            if let colors = palette, !colors.isEmpty {
                return Color(colors[index % colors.count])
            }
        }
        return .clear
    }
}
#endif
