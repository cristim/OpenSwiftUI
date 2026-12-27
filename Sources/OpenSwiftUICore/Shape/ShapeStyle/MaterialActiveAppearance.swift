// Copyright (C) 2026 Darling contributors

/// When materials look active and when inactive.
///
/// Materials are drawn with one look, the active one. So `inactive` and `matchWindow`, which need the other,
/// are not declared.
///
/// See https://developer.apple.com/documentation/swiftui/materialactiveappearance
@available(OpenSwiftUI_v6_0, *)
public struct MaterialActiveAppearance: Equatable, Sendable {
    private enum Storage {
        case automatic
        case active
    }

    private var storage: Storage

    /// The context and the conventions of the platform decide.
    ///
    /// The `bar` material should look inactive in an inactive window with this, which is not implemented.
    public static let automatic = MaterialActiveAppearance(storage: .automatic)

    /// Materials always look active.
    public static let active = MaterialActiveAppearance(storage: .active)
}

@available(OpenSwiftUI_v6_0, *)
private struct MaterialActiveAppearanceKey: EnvironmentKey {
    static var defaultValue: MaterialActiveAppearance { .automatic }
}

@available(OpenSwiftUI_v6_0, *)
extension EnvironmentValues {
    /// When materials look active, `automatic` unless a view sets it.
    ///
    /// See https://developer.apple.com/documentation/swiftui/environmentvalues/materialactiveappearance
    public var materialActiveAppearance: MaterialActiveAppearance {
        get { self[MaterialActiveAppearanceKey.self] }
        set { self[MaterialActiveAppearanceKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v6_0, *)
extension View {
    /// Sets when the materials in this view look active.
    ///
    /// See https://developer.apple.com/documentation/swiftui/view/materialactiveappearance(_:)
    nonisolated public func materialActiveAppearance(_ appearance: MaterialActiveAppearance) -> some View {
        environment(\.materialActiveAppearance, appearance)
    }
}
