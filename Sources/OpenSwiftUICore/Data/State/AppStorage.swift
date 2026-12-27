//
//  AppStorage.swift
//  OpenSwiftUICore
//

public import Foundation
import OpenAttributeGraphShims

/// A property that persists a value in user defaults and refreshes the view when it changes.
@available(OpenSwiftUI_v2_0, *)
@frozen
@propertyWrapper
public struct AppStorage<Value>: DynamicProperty, Sendable {
    @usableFromInline
    var location: UserDefaultLocation<Value>

    public var wrappedValue: Value {
        get { location.get() }
        nonmutating set { location.set(newValue) }
    }

    public var projectedValue: Binding<Value> {
        let location = location
        return Binding(get: { location.get() }, set: { location.set($0) })
    }

    public static func _makeProperty<V>(
        in buffer: inout _DynamicPropertyBuffer,
        container: _GraphValue<V>,
        fieldOffset: Int,
        inputs: inout _GraphInputs
    ) {
        let signal = Attribute(value: ())
        let observation = AppStorageObservation(host: .currentHost, signal: WeakAttribute(signal))
        let box = AppStoragePropertyBox<Value>(environment: inputs.environment, observation: observation)
        buffer.append(box, fieldOffset: fieldOffset)
        addTreeValue(signal, as: Value.self, at: fieldOffset, in: V.self, flags: .appStorageSignal)
    }
}

@available(OpenSwiftUI_v2_0, *)
extension AppStorage {
    public init(wrappedValue: Bool, _ key: String, store: UserDefaults? = nil) where Value == Bool {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.object(forKey: key) == nil ? wrappedValue : defaults.bool(forKey: key)
        } encode: { $0 }
    }

    /// Creates a property that reads and writes a floating-point user default.
    ///
    /// The value is `wrappedValue` when the store has no object for `key`.
    public init(wrappedValue: Double, _ key: String, store: UserDefaults? = nil) where Value == Double {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.object(forKey: key) == nil ? wrappedValue : defaults.double(forKey: key)
        } encode: { $0 }
    }

    /// Creates a property that reads and writes an integer user default.
    ///
    /// The value is `wrappedValue` when the store has no object for `key`.
    public init(wrappedValue: Int, _ key: String, store: UserDefaults? = nil) where Value == Int {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.object(forKey: key) == nil ? wrappedValue : defaults.integer(forKey: key)
        } encode: { $0 }
    }

    /// Creates a property that reads and writes a string user default.
    ///
    /// The value is `wrappedValue` when the store has no value readable as a string for `key`.
    public init(wrappedValue: String, _ key: String, store: UserDefaults? = nil) where Value == String {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.string(forKey: key) ?? wrappedValue
        } encode: { $0 }
    }

    /// Creates a property that reads and writes a user default through a string raw value.
    ///
    /// The value is `wrappedValue` when the store has no value readable as a valid raw value for `key`.
    public init(wrappedValue: Value, _ key: String, store: UserDefaults? = nil) where Value: RawRepresentable, Value.RawValue == String {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.string(forKey: key).flatMap(Value.init(rawValue:)) ?? wrappedValue
        } encode: { $0.rawValue }
    }
}

@available(OpenSwiftUI_v2_0, *)
extension AppStorage where Value: ExpressibleByNilLiteral {
    public init(_ key: String, store: UserDefaults? = nil) where Value == Int? {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.object(forKey: key) == nil ? nil : defaults.integer(forKey: key)
        } encode: { $0 }
    }

    /// Stores a `String?` under `key`; the key is absent while the value is `nil`.
    ///
    /// - Parameters:
    ///   - key: The key to read and write in the store.
    ///   - store: The user defaults store. When `nil`, the store from the
    ///     environment or the standard store is used.
    public init(_ key: String, store: UserDefaults? = nil) where Value == String? {
        location = UserDefaultLocation(key: key, explicitStore: store) { defaults, key in
            defaults.string(forKey: key)
        } encode: { $0 }
    }
}

@usableFromInline
final class UserDefaultLocation<Value>: @unchecked Sendable {
    private let key: String
    private let explicitStore: UserDefaults?
    private let inheritedStore: UserDefaults?
    private let read: @Sendable (UserDefaults, String) -> Value
    private let encode: @Sendable (Value) -> Any?

    init(
        key: String,
        explicitStore: UserDefaults?,
        inheritedStore: UserDefaults? = nil,
        read: @escaping @Sendable (UserDefaults, String) -> Value,
        encode: @escaping @Sendable (Value) -> Any?
    ) {
        self.key = key
        self.explicitStore = explicitStore
        self.inheritedStore = inheritedStore
        self.read = read
        self.encode = encode
    }

    private var store: UserDefaults { explicitStore ?? inheritedStore ?? .standard }

    func resolving(storeFromEnvironment: () -> UserDefaults?) -> UserDefaultLocation<Value> {
        guard explicitStore == nil else { return self }
        let inheritedStore = storeFromEnvironment()
        guard self.inheritedStore !== inheritedStore else { return self }
        return UserDefaultLocation(
            key: key,
            explicitStore: nil,
            inheritedStore: inheritedStore,
            read: read,
            encode: encode
        )
    }

    func get() -> Value {
        read(store, key)
    }

    func set(_ value: Value) {
        let store = store
        if let object = encode(value) {
            store.set(object, forKey: key)
        } else {
            store.removeObject(forKey: key)
        }
    }
}

private final class AppStorageObservation: @unchecked Sendable {
    weak var host: GraphHost?
    let signal: WeakAttribute<Void>
    private var token: (any NSObjectProtocol)?

    init(host: GraphHost, signal: WeakAttribute<Void>) {
        self.host = host
        self.signal = signal
        // Distinct UserDefaults instances can refer to the same suite.
        token = NotificationCenter.default.addObserver(
            forName: Notification.Name("NSUserDefaultsDidChangeNotification"),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            onMainThread { [weak self] in
                guard let self, let host = self.host else { return }
                host.asyncTransaction(.current, invalidating: self.signal)
            }
        }
    }

    deinit {
        if let token {
            NotificationCenter.default.removeObserver(token)
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
private struct AppStoragePropertyBox<Value>: DynamicPropertyBox {
    @Attribute var environment: EnvironmentValues
    let observation: AppStorageObservation
    private var value: Value?

    init(environment: Attribute<EnvironmentValues>, observation: AppStorageObservation) {
        _environment = environment
        self.observation = observation
    }

    mutating func reset() {
        value = nil
    }

    mutating func update(property: inout AppStorage<Value>, phase: ViewPhase) -> Bool {
        _ = observation.signal.changedValue()
        property.location = property.location.resolving { environment.appStorageStore }
        let newValue = property.location.get()
        let changed = value.map { !compareValues($0, newValue) } ?? true
        value = newValue
        return changed
    }
}

private struct AppStorageStoreKey: EnvironmentKey {
    static var defaultValue: UserDefaults? { nil }
}

extension EnvironmentValues {
    package var appStorageStore: UserDefaults? {
        get { self[AppStorageStoreKey.self] }
        set { self[AppStorageStoreKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Supplies a defaults store to descendants whose app storage has no explicit store.
    nonisolated public func defaultAppStorage(_ store: UserDefaults) -> some View {
        environment(\.appStorageStore, store)
    }
}
