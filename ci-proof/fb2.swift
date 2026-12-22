// G-FB2: what AppStorage.wrappedValue returns for various stored defaults. Public API only; calls and prints.
import Darwin
import Foundation
import SwiftUI

func say(_ line: String) {
    print("G-FB2 " + line)
    fflush(stdout)
}

DispatchQueue.global().asyncAfter(deadline: .now() + 60) {
    say("FAIL: watchdog")
    _exit(1)
}

say("os \(ProcessInfo.processInfo.operatingSystemVersionString)")

// Which image answers for SwiftUI.
var info = Dl_info()
if let address = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "$s7SwiftUI10AppStorageVMn"),
   dladdr(address, &info) != 0, let name = info.dli_fname {
    say("image SwiftUI path=\(String(cString: name))")
} else {
    say("image SwiftUI path=unresolved")
}

// MARK: table

let suiteName = "org.darlinghq.probe.gfb2.\(getpid()).\(UUID().uuidString)"
say("suite \(suiteName)")
guard let store = UserDefaults(suiteName: suiteName) else {
    say("FAIL: no suite")
    exit(1)
}
// Raw values match what UserDefaults may coerce a stored number or Bool into, so coercion is told apart from the default.
enum Choice: String {
    case a = "3"
    case b = "b"
    case c = "abc"
    case d = "3.5"
    case e = "1"
}

let stored: [(label: String, value: Any?)] = [
    ("nothing", nil),
    ("String:3", "3"),
    ("String:3.5", "3.5"),
    ("String:abc", "abc"),
    ("String:zzz", "zzz"),
    ("Int:3", 3),
    ("Double:3.5", 3.5),
    ("Bool:true", true),
    ("Data:01", Data([1])),
    ("Array:x", ["x"]),
]

var notStored = 0

/// A fresh key per cell; for "nothing" the key is never written.
func makeKey(_ type: String, _ index: Int) -> String {
    let key = "\(type).\(index)"
    if let value = stored[index].value {
        store.set(value, forKey: key)
        if store.object(forKey: key) == nil {
            say("FAIL: \(key) not stored")
            notStored += 1
        }
    } else if store.object(forKey: key) != nil {
        say("FAIL: key \(key) not absent")
    }
    return key
}

func describe(_ value: String) -> String { "\"\(value)\"" }
func describe(_ value: Choice) -> String { ".\(value) (raw \"\(value.rawValue)\")" }

for (i, item) in stored.enumerated() {
    let storage = AppStorage(wrappedValue: 9.5, makeKey("Double", i), store: store)
    say("Double \(item.label) -> \(storage.wrappedValue)")
}
for (i, item) in stored.enumerated() {
    let storage = AppStorage(wrappedValue: 9, makeKey("Int", i), store: store)
    say("Int \(item.label) -> \(storage.wrappedValue)")
}
for (i, item) in stored.enumerated() {
    let storage = AppStorage(wrappedValue: "def", makeKey("String", i), store: store)
    say("String \(item.label) -> \(describe(storage.wrappedValue))")
}
for (i, item) in stored.enumerated() {
    let storage = AppStorage(wrappedValue: Choice.b, makeKey("Enum", i), store: store)
    say("Enum \(item.label) -> \(describe(storage.wrappedValue))")
}

func describeObject(_ key: String) -> String {
    guard let object = store.object(forKey: key) else { return "absent" }
    var text = "\(object) class=\(String(cString: object_getClassName(object as AnyObject)))"
    if let number = object as? NSNumber { text += " objCType=\(String(cString: number.objCType))" }
    return text
}

// Control: Foundation's own coercions of the same values.
for (i, item) in stored.enumerated() {
    let key = makeKey("Control", i)
    let string = store.string(forKey: key).map { describe($0) } ?? "nil"
    say("CTL \(item.label) double=\(store.double(forKey: key)) integer=\(store.integer(forKey: key)) string=\(string) object=\(describeObject(key))")
}

// MARK: setter (may trap outside a view, so only on request)

var emptySetterCells = 0

func assign<Value>(_ type: String, _ newValue: Value, stores expected: NSObject, _ make: (String) -> AppStorage<Value>) {
    for (i, item) in stored.enumerated() {
        let key = makeKey("Set" + type, i)
        let storage = make(key)
        say("SET \(type) \(item.label) assigning \(newValue)")
        storage.wrappedValue = newValue
        say("SET \(type) \(item.label) object -> \(describeObject(key))")
        let matches = (store.object(forKey: key) as? NSObject)?.isEqual(expected) ?? false
        say("SET \(type) \(item.label) stored=\(matches ? "yes" : "no")")
        if store.object(forKey: key) == nil {
            say("FAIL: SET \(type) \(item.label) stored nothing")
            emptySetterCells += 1
        }
        say("SET \(type) \(item.label) readback -> \(storage.wrappedValue)")
    }
}

if CommandLine.arguments.dropFirst().contains("set") {
    assign("Double", 1.25, stores: NSNumber(value: 1.25)) { AppStorage(wrappedValue: 9.5, $0, store: store) }
    assign("Int", 42, stores: NSNumber(value: 42)) { AppStorage(wrappedValue: 9, $0, store: store) }
    assign("String", "new", stores: "new" as NSString) { AppStorage(wrappedValue: "def", $0, store: store) }
    assign("Enum", Choice.c, stores: Choice.c.rawValue as NSString) { AppStorage(wrappedValue: Choice.b, $0, store: store) }
}

store.removePersistentDomain(forName: suiteName)
if emptySetterCells > 0 {
    say("FAIL: \(emptySetterCells) setter cells stored nothing")
    exit(1)
}
if notStored > 0 {
    say("FAIL: \(notStored) values not stored")
    exit(1)
}
print("DONE: G-FB2")
