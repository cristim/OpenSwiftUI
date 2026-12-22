//
//  MacIdiomGroupBoxStyle.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 9FE0D7630001934EE287FFEB520F6F19 (SwiftUI)

#if os(macOS)
import Foundation
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

// MARK: - Const Value

private let approximateCornerRadius: CGFloat = 5.0
private let horizontalLabelInset: CGFloat = 10.0
private let verticalLabelInset: CGFloat = 3.0
private let contentToBackgroundInset: CGFloat = 5.0

// MARK: - MacIdiomGroupBoxStyle

struct MacIdiomGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: verticalLabelInset) {
            configuration.label
                .font(.subheadline)
                .padding(.leading, horizontalLabelInset)
            makeContent(configuration.content)
        }
        .spacing(Spacing())
    }

    private func makeContent<Content: View>(_ content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: approximateCornerRadius, style: .continuous)
        return VStack { content }
            .styleContext(.container, in: NoStyleContext())
            .styleContext(.container, in: WindowRootContext())
            .padding(contentToBackgroundInset)
            .clipShape(ContainerRelativeShape())
            .containerShape(shape)
            // Upstream draws the box with CoreUI, which is not linked here.
            .background(shape.fill(Color.primary.opacity(0.05)))
    }
}
#endif
