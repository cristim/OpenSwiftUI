//
//  PresentedWindowContent.swift
//  OpenSwiftUI
//
//  Status: WIP

#if OPENSWIFTUI_OPENCOMBINE
import OpenCombine
#else
import Combine
#endif
public import OpenSwiftUICore

// MARK: - PresentedWindowContent

/// The content of a window that presents a value.
@available(OpenSwiftUI_v4_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct PresentedWindowContent<Data, Content>: View where Data: Decodable & Encodable & Hashable, Content: View {
    private let content: (Binding<Data?>) -> Content

    // Optional so that renderers without windows can show the content.
    @Environment(\.presentedWindowValue)
    private var presentedValue

    nonisolated init(content: @escaping (Binding<Data?>) -> Content) {
        self.content = content
    }

    public var body: some View {
        if let presentedValue {
            PresentedValueView(presentedValue: presentedValue, content: content)
        } else {
            content(.constant(nil))
        }
    }
}

@available(*, unavailable)
extension PresentedWindowContent: Sendable {}

private struct PresentedValueView<Data, Content>: View where Data: Hashable, Content: View {
    @ObservedObject var presentedValue: PresentedWindowValue
    let content: (Binding<Data?>) -> Content

    var body: some View {
        content(Binding(
            get: { presentedValue.value?.base as? Data },
            set: { presentedValue.value = $0.map { AnyHashable($0) } }
        ))
    }
}

// MARK: - PresentedWindowValue

/// The value one window presents.
final class PresentedWindowValue: ObservableObject {
    @Published var value: AnyHashable?

    init(_ value: AnyHashable? = nil) {
        self.value = value
    }
}

private struct PresentedWindowValueKey: EnvironmentKey {
    static var defaultValue: PresentedWindowValue? { nil }
}

extension EnvironmentValues {
    var presentedWindowValue: PresentedWindowValue? {
        get { self[PresentedWindowValueKey.self] }
        set { self[PresentedWindowValueKey.self] = newValue }
    }
}
