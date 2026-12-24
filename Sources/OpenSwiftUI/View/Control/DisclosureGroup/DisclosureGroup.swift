// Copyright (C) 2026 Lubos Dolezel

public import Foundation
public import OpenSwiftUICore

/// A control that shows or hides content below a label.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct DisclosureGroup<Label: View, Content: View>: View {
    private let expansion: Binding<Bool>?
    private let content: () -> Content
    private let label: Label
    @State private var locallyExpanded = false

    nonisolated public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) {
        self.expansion = nil
        self.content = content
        self.label = label()
    }

    nonisolated public init(isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content,
                            @ViewBuilder label: () -> Label) {
        self.expansion = isExpanded
        self.content = content
        self.label = label()
    }

    public var body: some View {
        let isExpanded = expansion ?? $locallyExpanded
        if #available(OpenSwiftUI_v4_0, *) {
            ResolvedDisclosureGroupStyle(configuration: .init(isExpanded: isExpanded))
                .viewAlias(DisclosureGroupStyleConfiguration.Label.self) { label }
                .viewAlias(DisclosureGroupStyleConfiguration.Content.self) {
                    DeferredDisclosureContent(makeContent: content)
                }
        } else {
            DisclosureGroupControl(isExpanded: isExpanded, label: label,
                                   content: DeferredDisclosureContent(makeContent: content))
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
extension DisclosureGroup where Label == Text {
    nonisolated public init(_ title: LocalizedStringKey, @ViewBuilder content: @escaping () -> Content) {
        self.init(content: content) { Text(title) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, @ViewBuilder content: @escaping () -> Content) {
        self.init(content: content) { Text(title) }
    }

    nonisolated public init(_ title: LocalizedStringKey, isExpanded: Binding<Bool>,
                            @ViewBuilder content: @escaping () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, isExpanded: Binding<Bool>,
                                               @ViewBuilder content: @escaping () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }

    #if canImport(Darwin)
    @available(OpenSwiftUI_v4_0, *)
    @_disfavoredOverload
    nonisolated public init(_ title: LocalizedStringResource, @ViewBuilder content: @escaping () -> Content) {
        self.init(content: content) { Text(title) }
    }

    @available(OpenSwiftUI_v4_0, *)
    @_disfavoredOverload
    nonisolated public init(_ title: LocalizedStringResource, isExpanded: Binding<Bool>,
                            @ViewBuilder content: @escaping () -> Content) {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }
    #endif
}

@available(*, unavailable)
extension DisclosureGroup: Sendable {}

@available(OpenSwiftUI_v2_0, *)
private struct DeferredDisclosureContent<Content: View>: View {
    let makeContent: () -> Content

    var body: some View { makeContent() }
}

@available(OpenSwiftUI_v2_0, *)
struct DisclosureGroupControl<Label: View, Content: View>: View {
    @Binding var isExpanded: Bool
    let label: Label
    let content: Content
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(alignment: .leading) {
            Button {
                if isEnabled { isExpanded.toggle() }
            } label: {
                HStack {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    label
                }
            }
            .environment(\.buttonStyles, [])
            if isExpanded {
                content
            }
        }
    }
}
