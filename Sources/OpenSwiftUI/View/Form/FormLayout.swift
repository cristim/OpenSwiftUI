// Copyright (C) 2026 Lubos Dolezel

import OpenCoreGraphicsShims
import OpenSwiftUICore

@available(OpenSwiftUI_v4_0, *)
struct StyledFormLayout<Content: View>: View {
    let content: Content
    @Environment(\.formStyle) private var style

    var body: some View {
        if let style {
            AnyView(style.makeBody(configuration: FormStyleConfiguration(content: content)))
        } else {
            AutomaticFormLayout(content: content)
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
struct AutomaticFormLayout<Content: View>: View {
    let content: Content

    var body: some View {
        #if os(macOS)
        VStack(alignment: .leading, spacing: 8) { content }
            .modifier(FormContentInsets(defaultInset: 0))
        #else
        GroupedFormLayout(content: content)
        #endif
    }
}

@available(OpenSwiftUI_v1_0, *)
struct GroupedFormLayout<Content: View>: View {
    let content: Content

    var body: some View {
        #if os(macOS)
        ScrollView { rows }
        #else
        rows
        #endif
    }

    private var rows: some View {
        _VariadicView.Tree(GroupedFormRows()) {
            content.styleContext(GroupedFormStyleContext())
        }
        .modifier(FormContentInsets(defaultInset: 16))
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct FormContentInsets: ViewModifier {
    let defaultInset: CGFloat
    @Environment(\.formInsets) private var insets

    func body(content: Content) -> some View {
        content.padding(EdgeInsets(
            top: insets.top ?? defaultInset,
            leading: insets.leading ?? defaultInset,
            bottom: insets.bottom ?? defaultInset,
            trailing: insets.trailing ?? defaultInset
        ))
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct GroupedFormRows: _VariadicView.UnaryViewRoot {
    static var _viewListOptions: Int {
        _ViewListInputs.Options.requiresSections.rawValue
    }

    func body(children: _VariadicView.Children) -> some View {
        let sections = FormSection.collect(from: children)
        VStack(alignment: .leading, spacing: 16) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(section.headers, id: \.subviewID) { $0 }
                    if !section.rows.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(section.rows, id: \.subviewID) { row in
                                if row.subviewID != section.rows.first?.subviewID { Divider() }
                                row.padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
                    }
                    ForEach(section.footers, id: \.subviewID) { $0 }
                }
            }
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct FormSection: Identifiable {
    enum ID: Hashable {
        case section(UInt32)
        case unsectioned(ViewList.ID)
    }

    let id: ID
    var headers: [ViewList.View] = []
    var rows: [ViewList.View] = []
    var footers: [ViewList.View] = []

    static func collect(from children: _VariadicView.Children) -> [Self] {
        Update.ensure {
            var sections: [Self] = []
            var unsectioned: [ViewList.View] = []

            func flushRows() {
                guard let first = unsectioned.first else { return }
                sections.append(Self(id: .unsectioned(first.subviewID), rows: unsectioned))
                unsectioned = []
            }

            func views(_ node: ViewList.Node, start: inout Int, style: ViewList.IteratorStyle,
                       transform: inout ViewList.SublistTransform) -> [ViewList.View] {
                var views: [ViewList.View] = []
                node.applySublists(from: &start, style: style, transform: &transform) { sublist in
                    for index in sublist.start..<sublist.count {
                        views.append(ViewList.View(elements: sublist.elements, id: sublist.id,
                                                   index: index, count: sublist.count,
                                                   contentSubgraph: children.contentSubgraph))
                    }
                    return true
                }
                return views
            }

            func collectNode(_ start: inout Int, _ style: ViewList.IteratorStyle, _ node: ViewList.Node,
                             _ transform: inout ViewList.SublistTransform) -> Bool {
                switch node {
                case let .group(group):
                    return group.applyNodes(from: &start, style: style, transform: &transform, to: collectNode)
                case let .section(section):
                    flushRows()
                    var result = Self(id: .section(section.id))
                    section.applyNodes(from: &start, style: style, transform: &transform) { start, style, node, info, transform in
                        let items = views(node, start: &start, style: style, transform: &transform)
                        if info.isHeader {
                            result.headers.append(contentsOf: items)
                        } else if info.isFooter {
                            result.footers.append(contentsOf: items)
                        } else {
                            result.rows.append(contentsOf: items)
                        }
                        return true
                    }
                    if !result.headers.isEmpty || !result.rows.isEmpty || !result.footers.isEmpty {
                        sections.append(result)
                    }
                case .list, .sublist:
                    unsectioned.append(contentsOf: views(node, start: &start, style: style, transform: &transform))
                }
                return true
            }

            var start = 0
            var transform = children.transform
            children.list.applyNodes(from: &start, style: .init(), list: nil, transform: &transform, to: collectNode)
            flushRows()
            return sections
        }
    }
}
