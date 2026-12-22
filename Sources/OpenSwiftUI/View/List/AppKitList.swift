// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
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
    @Environment(\.defaultMinListHeaderHeight) private var minimumHeaderHeight
    @Environment(\.listAlternatesRows) private var alternatesRows
    @Environment(\.appKitListStyle) private var style
    @Environment(\.isEnabled) private var isEnabled
    @State private var anchor: Value?
    @State private var keyboard = ListKeyboardState<Value>()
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
        let isSectionHeader: Bool
        let expansion: Binding<Bool>?
    }
}

@available(OpenSwiftUI_v1_0, *)
extension ListRows: View {
    var body: some View {
        var occurrences: [AnyHashable: Int] = [:]
        let rows = children.enumerated().compactMap { index, child -> Row? in
            if style.appearance == .sidebar, child[IsEmptyViewTraitKey.self] { return nil }
            // Child IDs can repeat across separate section sublists. Hidden rows count
            // too, or collapsing a section would hand its IDs to later rows.
            let childID = child.id
            let occurrence = occurrences[childID, default: 0]
            occurrences[childID] = occurrence + 1
            let isSectionHeading: Bool
            var isSectionHeader = false
            var expansion: Binding<Bool>?
            if style.appearance == .sidebar {
                if #available(OpenSwiftUI_v4_0, *) {
                    isSectionHeader = child[IsSectionHeaderTraitKey.self]
                    isSectionHeading = isSectionHeader || child[IsSectionFooterTraitKey.self]
                    if child[IsCollapsibleTraitKey.self] {
                        expansion = child[IsExpandedTraitKey.self]
                    }
                    if !isSectionHeader, expansion?.wrappedValue == false { return nil }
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
            return Row(id: .init(childID: childID, occurrence: occurrence), content: child,
                       selectionValue: value, index: index, isSectionHeading: isSectionHeading,
                       isSectionHeader: isSectionHeader, expansion: expansion)
        }
        VStack(alignment: .leading, spacing: style.appearance == .sidebar ? 2 : 0) {
            ForEach(rows) { row in
                if row.isSectionHeading {
                    row.content
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .frame(maxWidth: .infinity, minHeight: row.isSectionHeader ? minimumHeaderHeight.map { max(0, $0) } : nil,
                               alignment: .leading)
                        .overlay(disclosure(row.isSectionHeader ? row.expansion : nil), alignment: .trailing)
                } else {
                    selectableRow(row, rows: rows)
                }
            }
        }
        .modifier(ListKeyboard(
            rows: rows.compactMap { row in row.selectionValue.map { (value: $0, content: row.content) } },
            selection: selection, anchor: $anchor, state: keyboard
        ))
        .padding(.horizontal, style.insetsRows ? 8 : 0)
        .padding(.vertical, style.appearance == .sidebar ? 6 : 0)
    }

    @ViewBuilder
    private func disclosure(_ expansion: Binding<Bool>?) -> some View {
        if let expansion {
            _DisclosureIndicator()
                .rotationEffect(.degrees(expansion.wrappedValue ? 90 : 0))
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
                .onTapGesture { expansion.wrappedValue.toggle() }
                .padding(.trailing, 8)
        }
    }

    @ViewBuilder
    @MainActor
    private func selectableRow(_ row: Row, rows: [Row]) -> some View {
        let selected = row.selectionValue.map { selection.contains($0) } ?? false
        let background = rowBackground(selected: selected, index: row.index)
        let badge = row.content[BadgeTraitKey.self]
        // Always the same stacks, so that a row keeps its state when its badge comes or goes.
        // The inner one keeps a Divider row horizontal.
        let view = HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) { row.content }
                .frame(maxWidth: .infinity, alignment: .leading)
            if badge != 0 {
                Text(verbatim: String(badge))
                    .foregroundColor(.secondary)
                    .accessibilityHidden(false)
                    .accessibilityLabel(String(badge))
            }
        }
            .padding(.horizontal, style.insetsRows ? 8 : 0)
            .frame(maxWidth: .infinity, minHeight: max(0, minimumRowHeight), alignment: .leading)
            .background(rowHighlight(background), alignment: .center)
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
                        keyboard.click(value)
                    }
            )
        } else {
            view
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
