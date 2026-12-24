//
//  FocusedValue.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: B1EDB9B13C46E98882FF0F0DFA69F617 (SwiftUI)

import OpenAttributeGraphShims
@_spi(Private)
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore

// MARK: - FocusedValue

/// A property wrapper for observing values from the focused view or one of its
/// ancestors.
@available(OpenSwiftUI_v2_0, *)
@propertyWrapper
public struct FocusedValue<Value>: DynamicProperty {
    @usableFromInline
    @frozen
    internal enum Content {
        case keyPath(KeyPath<FocusedValues, Value?>)
        case value(Value?)
    }

    @usableFromInline
    internal var content: FocusedValue<Value>.Content

    /// A new property wrapper for the given key path.
    public init(_ keyPath: KeyPath<FocusedValues, Value?>) {
        content = .keyPath(keyPath)
    }

    /// The published value, or `nil` when nothing publishes one.
    @inlinable
    public var wrappedValue: Value? {
        if case .value(let value) = content {
            return value
        } else {
            return nil
        }
    }

    public static func _makeProperty<V>(
        in buffer: inout _DynamicPropertyBuffer,
        container: _GraphValue<V>,
        fieldOffset: Int,
        inputs: inout _GraphInputs
    ) {
        buffer.append(FocusedValueBox<Value>(inputs: inputs), fieldOffset: fieldOffset)
    }
}

@available(*, unavailable)
extension FocusedValue: Sendable {}

@available(*, unavailable)
extension FocusedValue.Content: Sendable {}

// MARK: - FocusedBinding

/// A convenience property wrapper for observing and automatically unwrapping
/// state bindings from the focused view or one of its ancestors.
@available(OpenSwiftUI_v2_0, *)
@propertyWrapper
public struct FocusedBinding<Value>: DynamicProperty {
    @usableFromInline
    @frozen
    internal enum Content {
        case keyPath(KeyPath<FocusedValues, Binding<Value>?>)
        case value(Binding<Value>?)
    }

    @usableFromInline
    internal var content: FocusedBinding<Value>.Content

    /// A new property wrapper for the given key path.
    public init(_ keyPath: KeyPath<FocusedValues, Binding<Value>?>) {
        content = .keyPath(keyPath)
    }

    /// The unwrapped value of the published binding. Setting it does nothing
    /// when no binding is published.
    @inlinable
    public var wrappedValue: Value? {
        get {
            if case .value(let value) = content {
                return value?.wrappedValue
            } else {
                return nil
            }
        }
        nonmutating set {
            if case .value(let value) = content, let newValue = newValue {
                value?.wrappedValue = newValue
            }
        }
    }

    public static func _makeProperty<V>(
        in buffer: inout _DynamicPropertyBuffer,
        container: _GraphValue<V>,
        fieldOffset: Int,
        inputs: inout _GraphInputs
    ) {
        // Content has the same layout as FocusedValue<Binding<Value>>.Content.
        buffer.append(FocusedValueBox<Binding<Value>>(inputs: inputs), fieldOffset: fieldOffset)
    }
}

@available(*, unavailable)
extension FocusedBinding: Sendable {}

@available(*, unavailable)
extension FocusedBinding.Content: Sendable {}

// MARK: - View + focusedSceneValue

extension View {
    /// Publishes a value to the views and commands that read focused values,
    /// wherever focus is in the scene.
    ///
    /// - Parameters:
    ///   - keyPath: The key path to publish the value under.
    ///   - value: The value to publish.
    @available(OpenSwiftUI_v3_0, *)
    nonisolated public func focusedSceneValue<T>(
        _ keyPath: WritableKeyPath<FocusedValues, T?>,
        _ value: T
    ) -> some View {
        transformPreference(FocusedValueList.Key.self) { list in
            list.append { $0[keyPath: keyPath] = value }
        }
    }
}

// MARK: - FocusedValueKey

/// A protocol for identifier types used when publishing and observing focused
/// values.
///
/// Unlike ``EnvironmentKey``, `FocusedValueKey` has no default value
/// requirement, because the default value for a key is always `nil`.
@available(OpenSwiftUI_v2_0, *)
public protocol FocusedValueKey {
    associatedtype Value
}

// MARK: - FocusedValues

/// A collection of state exported by the focused view and its ancestors.
@available(OpenSwiftUI_v2_0, *)
public struct FocusedValues {
    var plist: PropertyList

    struct StorageOptions: OptionSet {
        let rawValue: UInt8
    }

    var storageOptions: FocusedValues.StorageOptions

    var navigationDepth: Int

    var seed: VersionSeed

    @usableFromInline
    internal init() {
        plist = PropertyList()
        storageOptions = []
        navigationDepth = -1
        seed = .empty
    }

    /// Reads and writes values associated with a given focused value key.

    public subscript<Key>(key: Key.Type) -> Key.Value? where Key: FocusedValueKey {
        get { plist[FocusedValuePropertyKey<Key>.self] }
        set {
            guard let newValue else {
                return
            }
            plist[FocusedValuePropertyKey<Key>.self] = newValue
        }
    }
}

@available(*, unavailable)
extension FocusedValues: Sendable {}

@available(OpenSwiftUI_v3_0, *)
extension FocusedValues: Equatable {
    public static func == (lhs: FocusedValues, rhs: FocusedValues) -> Bool {
        lhs.seed.matches(rhs.seed)
    }
}

// MARK: - FocusedValuePropertyKey

private struct FocusedValuePropertyKey<Key>: PropertyKey where Key: FocusedValueKey {
    static var defaultValue: Key.Value? { nil }
}

// MARK: - FocusedValueBox

private let missingFocusedValuesInput: Void = Log.runtimeIssues("This view graph does not provide focused values")

private struct FocusedValueBox<Value>: DynamicPropertyBox {
    @OptionalAttribute var focusedValues: FocusedValues?
    var keyPath: KeyPath<FocusedValues, Value?>?
    var value: Value?

    typealias Property = FocusedValue<Value>

    init(inputs: _GraphInputs) {
        let attribute = inputs.focusedValues
        if attribute == nil {
            _ = missingFocusedValuesInput
        }
        _focusedValues = OptionalAttribute(attribute)
    }

    mutating func update(property: inout Property, phase _: ViewPhase) -> Bool {
        guard case let .keyPath(propertyKeyPath) = property.content else {
            return false
        }
        let (focusedValues, focusedValuesChanged) = $focusedValues?.changedValue() ?? (.init(), false)
        let keyPathChanged = propertyKeyPath != keyPath
        if keyPathChanged {
            keyPath = propertyKeyPath
        }
        var valueChanged = keyPathChanged || focusedValuesChanged
        if valueChanged {
            let newValue = focusedValues[keyPath: propertyKeyPath]
            switch (value, newValue) {
            case (.none, .none):
                valueChanged = false
            case let (.some(old), .some(new)) where compareValues(old, new):
                valueChanged = false
            default:
                value = newValue
            }
        }
        property.content = .value(value)
        return valueChanged
    }
}

// MARK: - FocusedValueList

enum FocusedValueList {
    struct Key: HostPreferenceKey {
        static var defaultValue: [(inout FocusedValues) -> Void] { [] }

        static func reduce(
            value: inout [(inout FocusedValues) -> Void],
            nextValue: () -> [(inout FocusedValues) -> Void]
        ) {
            value.append(contentsOf: nextValue())
        }
    }
}

// MARK: - FocusedValuesInputKey

struct FocusedValuesInputKey: ViewInput {
    static var defaultValue: OptionalAttribute<FocusedValues> {
        .init()
    }
}

extension _ViewInputs {
    var focusedValues: Attribute<FocusedValues>? {
        get { base.focusedValues }
        set { base.focusedValues = newValue }
    }
}

// MARK: - FocusedValuesFeature

/// Gives a view graph the focused values its host is fed.
struct FocusedValuesFeature: ViewGraphFeature {
    @Attribute var focusedValues: FocusedValues

    init(graph: ViewGraph) {
        let oldSubgraph = Subgraph.current
        Subgraph.current = graph.globalSubgraph
        defer { Subgraph.current = oldSubgraph }
        _focusedValues = Attribute(value: .init())
    }

    mutating func modifyViewInputs(inputs: inout _ViewInputs, graph: ViewGraph) {
        inputs.focusedValues = $focusedValues
    }
}

extension ViewGraph {
    func setFocusedValues(_ values: FocusedValues) {
        guard let attribute = self[FocusedValuesFeature.self]?.pointee.$focusedValues else {
            return
        }
        let isUnchanged = Graph.withoutUpdate {
            attribute.hasValue && attribute.value.seed.matches(values.seed)
        }
        guard !isUnchanged else {
            return
        }
        if attribute.setValue(values) {
            delegate?.graphDidChange()
        }
    }
}

extension _GraphInputs {
    var focusedValues: Attribute<FocusedValues>? {
        get { self[FocusedValuesInputKey.self].attribute }
        set { self[FocusedValuesInputKey.self] = .init(newValue) }
    }
}
