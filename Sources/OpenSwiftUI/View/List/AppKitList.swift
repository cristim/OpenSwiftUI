// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore

/// A scrolling column of rows with optional single or multiple selection.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct List<SelectionValue: Hashable, Content: View>: View {
    @Environment(\.appKitListStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.selectionContextMenus) private var contextMenus
    @State private var contextMenu = ListContextMenu()
    private let selection: ListSelection<SelectionValue>
    private let content: Content

    init(selection: ListSelection<SelectionValue>, content: Content) {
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
        let entry = selection.isSelectable
            ? contextMenus[ObjectIdentifier(SelectionValue.self)] as? SelectionContextMenu<SelectionValue>
            : nil
        // Rows are marked only for a list that has a menu or primary action.
        let rows = entry == nil ? nil : contextMenu
        let action = entry?.primaryAction
        return ScrollView {
            if style.appearance == .sidebar {
                _VariadicView.Tree(SidebarListRoot(selection: selection, contextMenu: rows, primaryAction: action)) { content }
            } else {
                _VariadicView.Tree(ListRoot(selection: selection, contextMenu: rows, primaryAction: action)) { content }
            }
        }
        .environment(\.viewportMenu, isEnabled ? entry.map(menuProvider) : nil)
    }

    private func menuProvider(_ entry: SelectionContextMenu<SelectionValue>) -> ViewportMenuProvider {
        let selection = selection
        let contextMenu = contextMenu
        return { event, viewport, environment in
            contextMenu.menu(
                for: event, in: viewport, selection: selection, content: entry.menu, environment: environment
            )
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
    let contextMenu: ListContextMenu?
    let primaryAction: ((Set<Value>) -> Void)?

    func body(children: _VariadicView.Children) -> some View {
        ListRows(selection: selection, contextMenu: contextMenu, primaryAction: primaryAction, children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct SidebarListRoot<Value: Hashable>: _VariadicView.UnaryViewRoot {
    static var _viewListOptions: Int { _ViewListInputs.Options.requiresNonEmptyGroupParent.rawValue }

    let selection: ListSelection<Value>
    let contextMenu: ListContextMenu?
    let primaryAction: ((Set<Value>) -> Void)?

    func body(children: _VariadicView.Children) -> some View {
        ListRows(selection: selection, contextMenu: contextMenu, primaryAction: primaryAction, children: children)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct ListRows<Value: Hashable> {
    @Environment(\.defaultMinListRowHeight) private var minimumRowHeight
    @Environment(\.listAlternatesRows) private var alternatesRows
    @Environment(\.appKitListStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    @State private var anchor: Value?
    @State private var keyboard = ListKeyboardState<Value>()
    // The last plain click, which a second one on the same row makes a double click.
    @State private var lastClick: (row: Row.ID, time: Double)?
    let selection: ListSelection<Value>
    let contextMenu: ListContextMenu?
    let primaryAction: ((Set<Value>) -> Void)?
    let children: _VariadicView.Children

    nonisolated init(
        selection: ListSelection<Value>,
        contextMenu: ListContextMenu?,
        primaryAction: ((Set<Value>) -> Void)?,
        children: _VariadicView.Children
    ) {
        self.selection = selection
        self.contextMenu = contextMenu
        self.primaryAction = primaryAction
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
        .modifier(ListKeyboard(
            rows: rows.compactMap { row in row.selectionValue.map { (value: $0, content: row.content) } },
            selection: selection, anchor: $anchor, state: keyboard, primaryAction: primaryAction
        ))
        .padding(.horizontal, style.insetsRows ? 8 : 0)
        .padding(.vertical, style.appearance == .sidebar ? 6 : 0)
    }

    @ViewBuilder
    @MainActor
    private func selectableRow(_ row: Row, rows: [Row]) -> some View {
        let selected = row.selectionValue.map { selection.contains($0) } ?? false
        let background = rowBackground(selected: selected, index: row.index)
        let view = tintedRowContent(row)
            .padding(.horizontal, style.insetsRows ? 8 : 0)
            .frame(maxWidth: .infinity, minHeight: max(0, minimumRowHeight), alignment: .leading)
            .background(rowHighlight(background), alignment: .center)
            .background(rowMarker(row.selectionValue), alignment: .center)
        if let value = row.selectionValue, selection.isSelectable, isEnabled {
            view.contentShape(Rectangle()).gesture(
                SingleTapGesture<MouseEvent>()
                    .repeatCount(1)
                    .category(.select)
                    .requiredTapCount(1)
                    .onEnded { event in
                        // A Control click asks for the context menu.
                        guard !event.modifiers.contains(.control) else {
                            lastClick = nil
                            return
                        }
                        anchor = selection.click(
                            value, rows: rows.compactMap(\.selectionValue), anchor: anchor,
                            extending: event.modifiers.contains(.shift),
                            toggling: event.modifiers.contains(.command)
                        )
                        keyboard.click(value)
                        guard let primaryAction else { return }
                        guard event.modifiers.isDisjoint(with: [.command, .shift]) else {
                            lastClick = nil
                            return
                        }
                        let time = event.timestamp.seconds
                        if let lastClick, lastClick.row == row.id, time - lastClick.time <= NSEvent.doubleClickInterval {
                            self.lastClick = nil
                            primaryAction(contextMenuItems(clicked: value, selection: selection))
                        } else {
                            lastClick = (row.id, time)
                        }
                    }
            )
        } else {
            view
        }
    }

    @ViewBuilder
    private func rowMarker(_ value: Value?) -> some View {
        if let contextMenu, let value {
            ListRowMarker(value: value, menu: contextMenu)
        }
    }

    @ViewBuilder
    private func tintedRowContent(_ row: Row) -> some View {
        if #available(OpenSwiftUI_v3_0, *), let itemTint = row.content[ListItemTintTraitKey.self] {
            switch itemTint.storage {
            case let .fixed(color), let .preferred(color):
                row.content.tint(color)
            case .monochrome:
                row.content.tint(.primary)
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

    private func rowBackground(selected: Bool, index: Int) -> Color {
        if selected {
            return Color(NSColor.selectedContentBackgroundColor)
        }
        if (alternatesRows ?? style.alternatesRows) == true {
            let palette: [NSColor]? = NSColor.alternatingContentBackgroundColors
            if let colors = palette, !colors.isEmpty {
                return Color(colors[index % colors.count])
            }
        }
        return .clear
    }
}
#endif
