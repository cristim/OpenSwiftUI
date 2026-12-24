// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import CoreTransferable
public import Foundation
public import OpenSwiftUICore
import UniformTypeIdentifiers

@available(OpenSwiftUI_v4_0, *)
extension View {
    /// Accepts dropped items of a transferable type on this view.
    ///
    /// The items load after the drop, so the drop counts as accepted before `action` runs, and the value
    /// `action` returns is not used. Items that do not load are left out; without any, `action` is not called.
    nonisolated public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self,
        action: @escaping (_ items: [T], _ location: CGPoint) -> Bool,
        isTargeted: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        let types = importedTypes(of: payloadType)
        return dropTarget(of: types, isTargeted: isTargeted) { providers, location in
            loadItems(of: payloadType, from: providers) { items in
                if !items.isEmpty {
                    _ = action(items, location)
                }
            }
            return !providers.isEmpty
        }
    }
}

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Accepts dragged items of the types with the given identifiers on this view.
    nonisolated public func onDrop(
        of supportedTypes: [String],
        isTargeted: Binding<Bool>?,
        perform action: @escaping (_ providers: [NSItemProvider]) -> Bool
    ) -> some View {
        onDrop(of: supportedTypes, isTargeted: isTargeted) { providers, _ in action(providers) }
    }

    /// Accepts dragged items of the types with the given identifiers, and tells `action` where they were dropped.
    nonisolated public func onDrop(
        of supportedTypes: [String],
        isTargeted: Binding<Bool>?,
        perform action: @escaping (_ providers: [NSItemProvider], _ location: CGPoint) -> Bool
    ) -> some View {
        dropTarget(of: contentTypes(supportedTypes), isTargeted: { isTargeted?.wrappedValue = $0 }, perform: action)
    }

    /// Lets a delegate handle drags of the types with the given identifiers over this view.
    nonisolated public func onDrop(of supportedTypes: [String], delegate: any DropDelegate) -> some View {
        onDrop(of: contentTypes(supportedTypes), delegate: delegate)
    }
}

@available(OpenSwiftUI_v1_4, *)
extension DropInfo {
    public func hasItemsConforming(to types: [String]) -> Bool {
        hasItemsConforming(to: contentTypes(types))
    }

    public func itemProviders(for types: [String]) -> [NSItemProvider] {
        itemProviders(for: contentTypes(types))
    }
}

private func contentTypes(_ identifiers: [String]) -> [UTType] {
    identifiers.map { UTType($0) ?? UTType(importedAs: $0) }
}

private func importedTypes<T: Transferable>(of type: T.Type) -> [UTType] {
    guard #available(macOS 15.2, *) else {
        Log.runtimeIssues("dropDestination needs macOS 15.2 to find the content types of an item")
        return []
    }
    return type.importedContentTypes()
}

/// Loads one item from each provider and passes them on, in order, on the main thread.
private func loadItems<T: Transferable>(
    of type: T.Type,
    from providers: [NSItemProvider],
    completion: @escaping ([T]) -> Void
) {
    let loaded = LoadedItems<T>()
    let group = DispatchGroup()
    for (index, provider) in providers.enumerated() {
        group.enter()
        _ = provider.loadTransferable(type: type) { result in
            loaded.set(result, at: index)
            group.leave()
        }
    }
    group.notify(queue: .main) { completion(loaded.items) }
}

private final class LoadedItems<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var results: [Int: T] = [:]

    func set(_ result: Result<T, any Error>, at index: Int) {
        switch result {
        case let .success(item):
            lock.lock()
            defer { lock.unlock() }
            results[index] = item
        case let .failure(error):
            Log.runtimeIssues("dropDestination: an item could not be loaded: %@", [String(describing: error) as NSString])
        }
    }

    var items: [T] {
        lock.lock()
        defer { lock.unlock() }
        return results.sorted { $0.key < $1.key }.map(\.value)
    }
}
#endif
