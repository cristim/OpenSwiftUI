//
//  SceneStorage.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: WIP
//  ID: 1700ED20D4EA891B02973E899ABDB425 (SwiftUI)

import Foundation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) import OpenSwiftUICore

// MARK: - SceneStorage

/// A property that reads and writes a value that each scene saves and restores.
@available(OpenSwiftUI_v2_0, *)
@frozen
@propertyWrapper
public struct SceneStorage<Value>: DynamicProperty {
    @usableFromInline
    var _key: String

    @usableFromInline
    var _domain: String?

    @usableFromInline
    var _value: Value

    @usableFromInline
    var _location: AnyLocation<Value>?

    @usableFromInline
    var _transformBox: SceneStorageTransformBox

    private init(key: String, transformBox: SceneStorageTransformBox, defaultValue: Value) {
        _key = key
        _domain = nil
        _value = defaultValue
        _location = nil
        _transformBox = transformBox
    }

    public var wrappedValue: Value {
        get { getValue(forReading: true) }
        nonmutating set {
            _location?.set(newValue, transaction: Transaction())
        }
    }

    public var projectedValue: Binding<Value> {
        let value = getValue(forReading: false)
        guard let _location else {
            Log.runtimeIssues("Accessing SceneStorage outside of being installed on a View. This will result in a constant Binding of the default value and will not update.")
            return .constant(value)
        }
        return Binding(value: value, location: _location)
    }

    private func getValue(forReading: Bool) -> Value {
        guard let _location else {
            return _value
        }
        if GraphHost.isUpdating {
            if forReading {
                _location.wasRead = true
            }
            return _value
        } else {
            return _location.get()
        }
    }

    public static func _makeProperty<V>(
        in buffer: inout _DynamicPropertyBuffer,
        container: _GraphValue<V>,
        fieldOffset: Int,
        inputs: inout _GraphInputs
    ) {
        let signal = Attribute(value: ())
        let box = SceneStoragePropertyBox<Value>(environment: inputs.environment, signal: WeakAttribute(signal))
        buffer.append(box, fieldOffset: fieldOffset)
        addTreeValue(signal, as: Value.self, at: fieldOffset, in: V.self, flags: .sceneStorageSignal)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension SceneStorage: @unchecked Sendable where Value: Sendable {}

// MARK: - SceneStorage + Initializers

@available(OpenSwiftUI_v2_0, *)
extension SceneStorage {
    public init(wrappedValue: Value, _ key: String) where Value == Bool {
        self.init(key: key, transformBox: .propertyList, defaultValue: wrappedValue)
    }

    public init(wrappedValue: Value, _ key: String) where Value == Int {
        self.init(key: key, transformBox: .propertyList, defaultValue: wrappedValue)
    }

    public init(wrappedValue: Value, _ key: String) where Value == String {
        self.init(key: key, transformBox: .propertyList, defaultValue: wrappedValue)
    }

    public init(wrappedValue: Value, _ key: String) where Value: RawRepresentable, Value.RawValue == String {
        self.init(key: key, transformBox: .rawValue(Value.self), defaultValue: wrappedValue)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension SceneStorage where Value: Decodable, Value: Encodable {
    @_spi(Private)
    public init(wrappedValue: Value, _ key: String) {
        self.init(key: key, transformBox: .json(Value.self), defaultValue: wrappedValue)
    }
}

// MARK: - SceneStorageTransformBox

/// Converts a value to and from the property list object that is saved for it.
@available(OpenSwiftUI_v2_0, *)
@usableFromInline
class SceneStorageTransformBox {
    let decode: (Any) -> Any?
    let encode: (Any) -> Any?

    init(decode: @escaping (Any) -> Any?, encode: @escaping (Any) -> Any?) {
        self.decode = decode
        self.encode = encode
    }

    @usableFromInline
    deinit {}

    static var propertyList: SceneStorageTransformBox {
        SceneStorageTransformBox { $0 } encode: { $0 }
    }

    static func rawValue<T>(_: T.Type) -> SceneStorageTransformBox where T: RawRepresentable, T.RawValue == String {
        SceneStorageTransformBox {
            ($0 as? String).flatMap { T(rawValue: $0) }
        } encode: {
            ($0 as? T)?.rawValue
        }
    }

    static func json<T>(_: T.Type) -> SceneStorageTransformBox where T: Decodable, T: Encodable {
        SceneStorageTransformBox {
            guard let data = $0 as? Data else { return nil }
            do {
                // `try?` would read a saved nil of an optional T as a failure.
                return try JSONDecoder().decode(T.self, from: data) as Any
            } catch {
                Log.externalWarning("SceneStorage could not decode a saved value: \(error)")
                return nil
            }
        } encode: {
            guard let value = $0 as? T else { return nil }
            do {
                return try JSONEncoder().encode(value)
            } catch {
                Log.externalWarning("SceneStorage could not encode a value: \(error)")
                return nil
            }
        }
    }
}

@available(*, unavailable)
extension SceneStorageTransformBox: Sendable {}

// MARK: - SceneStoragePropertyBox

@available(OpenSwiftUI_v2_0, *)
private struct SceneStoragePropertyBox<Value>: DynamicPropertyBox {
    @Attribute var environment: EnvironmentValues
    let signal: WeakAttribute<Void>
    private var location: ObservableLocation<Value>?

    init(environment: Attribute<EnvironmentValues>, signal: WeakAttribute<Void>) {
        _environment = environment
        self.signal = signal
    }

    mutating func reset() {
        location?.removeObserver(signal: signal)
        location = nil
    }

    mutating func update(property: inout SceneStorage<Value>, phase: ViewPhase) -> Bool {
        let isInitial = location == nil
        if location == nil {
            if let existing = property._location as? ObservableLocation<Value> {
                location = existing
            } else if let values = environment.sceneStorageValues {
                let newLocation = values.location(
                    forKey: property._key,
                    defaultValue: property._value,
                    transformBox: property._transformBox
                )
                newLocation.addObserver(host: .currentHost, signal: signal)
                location = newLocation
            }
        }
        guard let location else {
            Log.externalWarning("SceneStorage is only for use with the OpenSwiftUI app life cycle.")
            return false
        }
        let signalChanged = signal.changedValue()?.changed ?? false
        if signalChanged, !isInitial {
            environment.sceneStorageValues?.didChange?()
        }
        property._value = location.updateValue
        property._location = location
        return isInitial || (signalChanged && location.wasRead)
    }
}

// MARK: - SceneStorageValues

/// The scene storage of one scene: one location for each key.
class SceneStorageValues {
    private struct Entry {
        let location: AnyObject
        let encodedValue: () -> Any?
    }

    private let encodedValues: [AnyHashable: Any]
    private var entries: [String: Entry] = [:]

    /// Called after a view saw one of the values change.
    var didChange: (() -> Void)?

    init(_ encodedValues: [AnyHashable: Any] = [:]) {
        self.encodedValues = encodedValues
    }

    func location<Value>(
        forKey key: String,
        defaultValue: Value,
        transformBox: SceneStorageTransformBox
    ) -> ObservableLocation<Value> {
        if let location = entries[key]?.location as? ObservableLocation<Value> {
            return location
        }
        let savedValue = encodedValues[key].flatMap(transformBox.decode).flatMap { $0 as? Value }
        let location = ObservableLocation(initialValue: savedValue ?? defaultValue)
        entries[key] = Entry(location: location) { transformBox.encode(location.get()) }
        return location
    }

    /// The saved values, with the current value of every key in use.
    func restoredValue() -> [AnyHashable: Any] {
        var result = encodedValues
        for (key, entry) in entries {
            result[key] = entry.encodedValue()
        }
        return result
    }
}

// MARK: - EnvironmentValues + sceneStorageValues

private struct SceneStorageValuesKey: EnvironmentKey {
    static let defaultValue: WeakBox<SceneStorageValues>? = nil
}

extension EnvironmentValues {
    var sceneStorageValues: SceneStorageValues? {
        get { self[SceneStorageValuesKey.self]?.base }
        set { self[SceneStorageValuesKey.self] = newValue.map(WeakBox.init) }
    }
}
