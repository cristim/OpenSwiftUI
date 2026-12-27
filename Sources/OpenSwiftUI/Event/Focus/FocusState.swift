//
//  FocusState.swift
//  OpenSwiftUI
//
//  Audited for 3.5.2
//  Status: WIP
//  ID: 274D264A38B51DC68ACC48A91353B7D0

import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly) public import OpenSwiftUICore

@frozen
@propertyWrapper
public struct FocusState<Value>: DynamicProperty where Value: Hashable {
    @frozen
    @propertyWrapper
    public struct Binding {
        @OpenSwiftUI.Binding
        private var binding: Value
        
        init(binding: OpenSwiftUI.Binding<Value>) {
            _binding = binding
        }
        
        public var wrappedValue: Value {
            get { binding }
            nonmutating set { binding = newValue }
        }

        public var projectedValue: FocusState<Value>.Binding {
            self
        }
        
        func focusRequest(matching value: Value) -> FocusRequest? {
            guard let location = _binding.location as? FocusStoreLocation<Value> else {
                return nil
            }
            return FocusRequest(
                location: ObjectIdentifier(location),
                value: AnyHashable(value),
                requested: wrappedValue == value,
                // Weak, because requests are remembered after their view is gone.
                matches: { [weak location] in location?.get() == value },
                update: { [weak location] focused in
                    guard let location else { return }
                    if focused {
                        location.set(value, transaction: Transaction())
                    } else if location.get() == value {
                        location.set(location.resetValue, transaction: Transaction())
                    }
                }
            )
        }
    }

    var value: Value
    var location: AnyLocation<Value>?
    var resetValue: Value
    public var wrappedValue: Value {
        get {
            getValue(forReading: true)
        }
        nonmutating set {
            guard let location else {
                return
            }
            location.set(newValue, transaction: Transaction())
        }
    }

    public var projectedValue: FocusState<Value>.Binding {
        let value = getValue(forReading: false)
        let binding: OpenSwiftUI.Binding<Value>
        if let location {
            binding = OpenSwiftUI.Binding(value: value, location: location)
        } else {
            Log.runtimeIssues("Accessing FocusState's value outside of the body of a View. This will result in a constant Binding of the initial value and will not update.")
            binding = .constant(value)
        }
        return Binding(binding: binding)
    }
    
    public static func _makeProperty<V>(in buffer: inout _DynamicPropertyBuffer, container: _GraphValue<V>, fieldOffset: Int, inputs: inout _GraphInputs) {
        let signal = Attribute(value: ())
        buffer.append(FocusStatePropertyBox<Value>(signal: WeakAttribute(signal)), fieldOffset: fieldOffset)
        addTreeValue(signal, as: Value.self, at: fieldOffset, in: V.self, flags: .stateSignal)
    }
    
    init(value: Value, location: AnyLocation<Value>?, resetValue: Value) {
        self.value = value
        self.location = location
        self.resetValue = resetValue
    }

    public init() where Value == Bool {
        value = false
        location = nil
        resetValue = false
    }
    
    public init<T>() where Value == T?, T: Hashable {
        value = nil
        location = nil
        resetValue = nil
    }
    
    private func getValue(forReading: Bool) -> Value {
        guard let location else {
            return value
        }
        if GraphHost.isUpdating {
            if forReading {
                location.wasRead = true
            }
            return value
        } else {
            return location.get()
        }
    }
}

struct FocusStatePropertyBox<Value: Hashable>: DynamicPropertyBox {
    let signal: WeakAttribute<Void>
    var location: FocusStoreLocation<Value>?

    func destroy() {
        location?.storage.invalidate()
    }

    mutating func reset() {
        location?.storage.invalidate()
        location = nil
    }

    mutating func update(property: inout FocusState<Value>, phase: _GraphInputs.Phase) -> Bool {
        let oldLocation = location
        let location = oldLocation ?? FocusStoreLocation(
            resetValue: property.resetValue,
            host: .currentHost,
            signal: signal
        )
        self.location = location
        let changed = signal.changedValue()?.changed ?? false
        property.value = location.storage.updateValue
        property.location = location
        return oldLocation == nil || (changed && location.wasRead)
    }
}
