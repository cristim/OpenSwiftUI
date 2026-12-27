//
//  ListStyle.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP

import OpenSwiftUICore

struct AnyListStyleContext: StyleContext {}

struct GroupedFormStyleContext: StyleContext {}

struct ColumnsFormStyleContext: StyleContext {}

struct FormBoxStyleContext: StyleContext {}

struct GroupedFormValueStyleContext: StyleContext {}

struct GroupedFormTextFieldStyleContext: StyleContext {}

struct RadioGroupStyleContext: StyleContext {}

struct ColumnarLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .trailing) {
                LabelGroup { configuration.label }
            }
            HStack {
                configuration.content
            }
            .alignmentGuide(.formValue) { $0[.leading] }
        }
    }
}

struct AccessibilityLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        _openSwiftUIUnimplementedFailure()
    }
}

struct FormBoxLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        _openSwiftUIUnimplementedFailure()
    }
}

struct GroupedFormLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        LeadingTrailingLabeledContentStyle(spacing: nil).makeBody(configuration: configuration)
    }
}

struct GroupedFormTextFieldLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        _openSwiftUIUnimplementedFailure()
    }
}

struct ToolbarLabeledContentStyle: LabeledContentStyle {
    @Environment(\.labelsVisibility)
    private var labelsVisibility: Visibility

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        if labelsVisibility == .visible {
            HStack {
                configuration.label
                configuration.content
            }
        } else {
            configuration.content
        }
    }
}
