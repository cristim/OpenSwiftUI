// Copyright (C) 2026 Lubos Dolezel

@_spi(Private)
public import OpenSwiftUICore

// MARK: - navigationTitle

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Configures the view's title for purposes of navigation, using a localized string.
    nonisolated public func navigationTitle(_ titleKey: LocalizedStringKey) -> some View {
        navigationTitle(Text(titleKey))
    }

    /// Configures the view's title for purposes of navigation, using a string.
    nonisolated public func navigationTitle<S>(_ title: S) -> some View where S: StringProtocol {
        navigationTitle(Text(title))
    }

    /// Configures the view's title for purposes of navigation, using a text view.
    @available(OpenSwiftUI_v3_0, *)
    nonisolated public func navigationTitle(_ title: Text) -> some View {
        preference(key: NavigationTitleKey.self, value: NavigationTitleStorage(title: title))
    }
}

// MARK: - navigationSubtitle

@available(iOS 26.0, macCatalyst 14.0, macOS 11.0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension View {
    /// Configures the view's subtitle for purposes of navigation, using a string.
    @_disfavoredOverload
    nonisolated public func navigationSubtitle<S>(_ subtitle: S) -> some View where S: StringProtocol {
        preference(key: NavigationSubtitleKey.self, value: Text(subtitle))
    }
}

// MARK: - navigationDestination

/// A destination a `navigationDestination(for:destination:)` modifier registered for one data type.
struct NavigationDestinationRegistration {
    let dataType: ObjectIdentifier
    let makeView: (AnyHashable) -> AnyView?
}

/// The destinations registered by the views of a hierarchy, innermost first.
struct NavigationDestinationsKey: HostPreferenceKey {
    static var defaultValue: [NavigationDestinationRegistration] { [] }

    static func reduce(value: inout [NavigationDestinationRegistration], nextValue: () -> [NavigationDestinationRegistration]) {
        value.append(contentsOf: nextValue())
    }
}

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Associates a destination view with a presented data type for use within a navigation stack.
    ///
    /// Stub: no navigation container exists yet, so a registered destination is only recorded in the
    /// view hierarchy's preferences and never presented; how a container resolves it is not established.
    ///
    /// - Parameters:
    ///   - data: The type of data that this destination matches.
    ///   - destination: A view builder that defines a view to display when the stack's navigation state
    ///     contains a value of type `data`.
    nonisolated public func navigationDestination<D, C>(
        for data: D.Type,
        @ViewBuilder destination: @escaping (D) -> C
    ) -> some View where D: Hashable, C: View {
        let registration = NavigationDestinationRegistration(dataType: ObjectIdentifier(data)) { value in
            (value.base as? D).map { AnyView(destination($0)) }
        }
        return preference(key: NavigationDestinationsKey.self, value: [registration])
    }
}
