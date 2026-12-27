// Copyright (C) 2026 Darling contributors

public import OpenSwiftUICore

@available(OpenSwiftUI_v4_4, *)
struct PresentationBackgroundKey: PreferenceKey {
    static var defaultValue: AnyShapeStyle? { nil }

    static func reduce(value: inout AnyShapeStyle?, nextValue: () -> AnyShapeStyle?) {
        value = value ?? nextValue()
    }
}

@available(OpenSwiftUI_v4_4, *)
extension View {
    /// Fills the sheet that contains this view with a style.
    ///
    ///     .sheet(isPresented: $showSettings) {
    ///         SettingsView()
    ///             .presentationBackground(Color.yellow)
    ///     }
    ///
    /// The background covers the whole sheet, not only this view. A sheet is always opaque on macOS: a translucent
    /// style shows the background of the window of the sheet, not what is behind the sheet.
    ///
    /// See https://developer.apple.com/documentation/swiftui/view/presentationbackground(_:)
    nonisolated public func presentationBackground<S>(_ style: S) -> some View where S: ShapeStyle {
        preference(key: PresentationBackgroundKey.self, value: AnyShapeStyle(style))
    }
}
