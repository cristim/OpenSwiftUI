//
//  AccessoryBarModifier.swift
//  OpenSwiftUI
//
//  Status: GUESS: only the exported names and types are known; behavior is inferred.

public import OpenSwiftUICore

@_spi(Private)
@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Guess: puts `content` in a bar above this view.
    /// A `Section` given to it loses its grouping.
    nonisolated public func accessoryBar<Content>(
        @ViewBuilder content: () -> Content
    ) -> some View where Content: View {
        let bar = content()
        return VStack(spacing: 0) {
            HStack { bar }
            self
        }
    }

    /// Guess: adds an information button after this view.
    /// A `Section` given to it loses its grouping.
    nonisolated public func formInfoAction(action: @escaping () -> Void) -> some View {
        HStack {
            self
            Button(action: action) { Image(systemName: "info.circle") }
                .buttonStyle(.plain)
        }
    }
}
