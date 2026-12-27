// Copyright (C) 2026 Darling contributors

#if os(macOS)
public import OpenSwiftUICore

/// Arranges its children side by side, with dividers that the user can drag to resize them.
@available(OpenSwiftUI_v1_0, *)
public nonisolated struct HSplitView<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    @MainActor
    public var body: some View {
        _VariadicView.Tree(SplitRoot(axis: .horizontal)) { content }
    }
}

@available(*, unavailable)
extension HSplitView: Sendable {}
#endif
