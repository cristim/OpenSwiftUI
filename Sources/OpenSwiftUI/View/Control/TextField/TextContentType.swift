// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

private struct TextContentTypeKey: EnvironmentKey {
    static var defaultValue: String? { nil }
}

@available(OpenSwiftUI_v1_0, *)
extension EnvironmentValues {
    /// The kind of content that text input in this environment expects, or `nil` when no view has said.
    ///
    /// The value is only recorded; hosted AppKit text fields do not consult it yet.
    public var textContentType: String? {
        get { self[TextContentTypeKey.self] }
        set { self[TextContentTypeKey.self] = newValue }
    }
}
