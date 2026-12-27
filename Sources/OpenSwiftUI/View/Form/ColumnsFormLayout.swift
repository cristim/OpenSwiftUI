// Copyright (C) 2026 Darling contributors

import OpenCoreGraphicsShims
import OpenSwiftUICore

extension HorizontalAlignment {
    private enum FormValue: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[.leading] }
    }

    /// Where the values of a form in columns start. A row without a label is a value.
    static let formValue = HorizontalAlignment(FormValue.self)
}

/// Stacks the rows of a form vertically with their values on one line.
///
/// A row with a shorter label starts further right and gets less width, so that rows that fill the width end together.
@available(OpenSwiftUI_v4_0, *)
struct ColumnsFormLayout: Layout {
    let spacing: CGFloat

    static var layoutProperties: LayoutProperties {
        var properties = LayoutProperties()
        properties.stackOrientation = .vertical
        return properties
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = rows(of: subviews, in: proposal).map(\.frame)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.last?.maxY ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, row) in zip(subviews, rows(of: subviews, in: proposal)) {
            let position = CGPoint(x: bounds.minX + row.frame.minX, y: bounds.minY + row.frame.minY)
            subview.place(at: position, proposal: row.proposal)
        }
    }

    private func rows(of subviews: Subviews, in proposal: ProposedViewSize) -> [(frame: CGRect, proposal: ProposedViewSize)] {
        let labels = subviews.map { $0.dimensions(in: ProposedViewSize(width: proposal.width, height: nil))[.formValue] }
        let widest = labels.max() ?? 0
        var proposals = labels.map { label in
            ProposedViewSize(width: proposal.width.map { max(0, $0 - (widest - label)) }, height: nil)
        }
        if let height = proposal.height {
            shareHeight(height - spacing * CGFloat(max(0, subviews.count - 1)), among: subviews, proposals: &proposals)
        }
        let dimensions = zip(subviews, proposals).map { $0.dimensions(in: $1) }
        let value = dimensions.map { $0[.formValue] }.max() ?? 0
        var y: CGFloat = 0
        return zip(dimensions, proposals).map { row, proposal in
            defer { y += row.height + spacing }
            return (CGRect(x: value - row[.formValue], y: y, width: row.width, height: row.height), proposal)
        }
    }

    /// Offers every row an equal part of the height that the less flexible rows leave, as a stack does.
    private func shareHeight(_ height: CGFloat, among subviews: Subviews, proposals: inout [ProposedViewSize]) {
        func rowHeight(_ index: Int, in height: CGFloat) -> CGFloat {
            subviews[index].sizeThatFits(ProposedViewSize(width: proposals[index].width, height: height)).height
        }
        let flexibility = subviews.indices.map { rowHeight($0, in: .infinity) - rowHeight($0, in: 0) }
        var remaining = max(0, height)
        for (position, index) in subviews.indices.sorted(by: { flexibility[$0] < flexibility[$1] }).enumerated() {
            let share = remaining / CGFloat(subviews.count - position)
            if remaining.isFinite { remaining = max(0, remaining - rowHeight(index, in: share)) }
            proposals[index].height = share
        }
    }
}
