//
//  StandardObservation.swift
//  OpenSwiftUICore
//

#if OPENSWIFTUI_DARLING_OBSERVATION
import Foundation
import OpenAttributeGraphShims
@_spi(SwiftUI)
import Observation

/// Type-erased wrapper around a standard `ObservationTracking._AccessList`.
package struct StandardObservationAccessList {
    fileprivate let storage: Any

    @available(OpenSwiftUI_v5_0, *)
    fileprivate init(_ accessList: Observation.ObservationTracking._AccessList) {
        self.storage = accessList
    }
}

package struct StandardObservationScope {
    var accessLists: [StandardObservationAccessList] = []
    var active = false
    var shouldReplace = true
}

private let currentStandardObservationScope = ThreadSpecific(StandardObservationScope())

package func _hasActiveStandardObservationScope() -> Bool {
    currentStandardObservationScope.value.active
}

package func _markStandardObservationReplacing() {
    guard currentStandardObservationScope.value.active else { return }
    currentStandardObservationScope.value.shouldReplace = true
}

package func _standardObservationAccessCount() -> Int {
    currentStandardObservationScope.value.accessLists.count
}

package func _pushStandardObservationScope(replacing: Bool) -> StandardObservationScope {
    let previous = currentStandardObservationScope.value
    currentStandardObservationScope.value = StandardObservationScope(
        accessLists: [],
        active: true,
        shouldReplace: replacing
    )
    return previous
}

package func _popStandardObservationScope(_ previous: StandardObservationScope) -> (accessLists: [StandardObservationAccessList], shouldReplace: Bool) {
    let current = currentStandardObservationScope.value
    currentStandardObservationScope.value = previous
    return (current.accessLists, current.shouldReplace)
}

package func _captureStandardObservation<T>(_ body: () throws -> T) rethrows -> (value: T, accessLists: [StandardObservationAccessList]) {
    let previous = _pushStandardObservationScope(replacing: true)
    let result: Result<T, any Error>
    do {
        result = .success(try body())
    } catch {
        result = .failure(error)
    }
    let captured = _popStandardObservationScope(previous)
    switch result {
    case let .success(value):
        return (value, captured.accessLists)
    case let .failure(error):
        throw error
    }
}

/// Collects standard Observation accesses made during `body`, appending any non-nil access list to the active scope.
@available(OpenSwiftUI_v5_0, *)
package func _collectStandardObservation<T>(_ body: () throws -> T) rethrows -> (value: T, accessList: StandardObservationAccessList?) {
    var capturedError: (any Error)?
    let (result, accesses): (T?, Observation.ObservationTracking._AccessList?) = Observation._collectObservationAccesses {
        do {
            return try body()
        } catch {
            capturedError = error
            return nil
        }
    }
    let wrapped = accesses.map(StandardObservationAccessList.init)
    if let wrapped, currentStandardObservationScope.value.active {
        currentStandardObservationScope.value.accessLists.append(wrapped)
    }
    if let capturedError {
        throw capturedError
    }
    return (result!, wrapped)
}

/// Installs standard Observation access lists on `attribute`.
///
/// When `replacing` is `true`, any existing group for `attribute` is removed and cancelled even if `accessLists` is empty.
/// When `replacing` is `false`, `accessLists` are merged into the existing group and an empty list leaves it intact.
package func _installStandardObservation<T>(
    accessLists: [StandardObservationAccessList],
    attribute: Attribute<T>,
    replacing: Bool = true
) {
    guard #available(OpenSwiftUI_v5_0, *) else { return }
    let subgraph = attribute.identifier.subgraph2
    let key = AnyWeakAttribute(attribute.identifier)
    let graphHost = GraphHost.currentHost
    let observations = graphHost.standardBodyObservations

    if accessLists.isEmpty {
        if replacing, let removed = observations.remove(for: key) {
            for cancel in removed.cancels {
                cancel()
            }
            subgraph?.removeObserver(removed.observerID)
        }
        return
    }

    guard let subgraph else { return }
    let host = WeakUncheckedSendable(graphHost)
    let trackings = accessLists.compactMap { wrapped -> Observation.ObservationTracking? in
        guard let list = wrapped.storage as? Observation.ObservationTracking._AccessList else {
            return nil
        }
        return Observation.ObservationTracking(list)
    }
    guard !trackings.isEmpty else { return }

    if replacing, let previous = observations.remove(for: key) {
        for cancel in previous.cancels {
            cancel()
        }
        subgraph.removeObserver(previous.observerID)
    }

    let cancels: [@Sendable () -> Void] = trackings.map { tracking in
        { tracking.cancel() }
    }
    let newObserverID = subgraph.addObserver { [weak observations] in
        guard let removed = observations?.remove(for: key) else { return }
        for cancel in removed.cancels {
            cancel()
        }
    }
    let installResult = observations.install(
        cancels: cancels,
        observerID: newObserverID,
        for: key,
        replacing: replacing
    ) { group in
        for tracking in trackings {
            Observation.ObservationTracking._installTracking(
                tracking,
                didSet: { [weak observations, weak group] _ in
                    Update.ensure {
                        guard let group,
                              let taken = observations?.takeChange(for: key, from: group) else { return }
                        for cancel in taken.cancels {
                            cancel()
                        }
                        if let subgraph = key.attribute?.subgraph2 {
                            subgraph.removeObserver(taken.observerID)
                        }
                        guard key.attribute != nil, let host = host.value else { return }
                        host.asyncTransaction(
                            Transaction.current,
                            mutation: InvalidatingGraphMutation(attribute: key),
                            style: isMainThreadOrMainQueue() ? .immediate : .deferred
                        )
                    }
                }
            )
        }
    }
    if installResult.discardNewObserver {
        subgraph.removeObserver(newObserverID)
    }
    if installResult.cancelledImmediately {
        for cancel in cancels {
            cancel()
        }
    }
}

/// Registers the standard Observation accesses made during an actual body evaluation.
@available(OpenSwiftUI_v5_0, *)
package func withStandardObservation<T>(_ body: () -> T) -> T {
    guard let attribute = AnyAttribute.current else {
        return body()
    }
    let (value, wrapped) = _collectStandardObservation(body)
    _installStandardObservation(
        accessLists: wrapped.map { [$0] } ?? [],
        attribute: Attribute<Void>(identifier: attribute),
        replacing: true
    )
    return value
}

package final class StandardBodyObservations: @unchecked Sendable {
    private let lock = NSLock()
    private var active: [AnyWeakAttribute: Group] = [:]
    private var isInvalidated = false

    final class Group: @unchecked Sendable {
        let observerID: Int
        var cancels: [@Sendable () -> Void]
        fileprivate var changed = false

        init(observerID: Int, cancels: [@Sendable () -> Void]) {
            self.observerID = observerID
            self.cancels = cancels
        }
    }

    func remove(for key: AnyWeakAttribute) -> (observerID: Int, cancels: [@Sendable () -> Void])? {
        lock.lock()
        guard let group = active.removeValue(forKey: key) else {
            lock.unlock()
            return nil
        }
        let result = (observerID: group.observerID, cancels: group.cancels)
        group.cancels.removeAll()
        lock.unlock()
        return result
    }

    func install(
        cancels: [@Sendable () -> Void],
        observerID: Int,
        for key: AnyWeakAttribute,
        replacing: Bool,
        track: (Group) -> Void
    ) -> (discardNewObserver: Bool, cancelledImmediately: Bool) {
        lock.lock()
        guard !isInvalidated else {
            lock.unlock()
            return (discardNewObserver: true, cancelledImmediately: true)
        }
        let group: Group
        let discardNewObserver: Bool
        if !replacing, let existing = active[key], !existing.changed {
            existing.cancels.append(contentsOf: cancels)
            group = existing
            discardNewObserver = true
        } else {
            group = Group(observerID: observerID, cancels: cancels)
            active[key] = group
            discardNewObserver = false
        }
        track(group)
        lock.unlock()
        return (discardNewObserver: discardNewObserver, cancelledImmediately: false)
    }

    func takeChange(for key: AnyWeakAttribute, from group: Group) -> (observerID: Int, cancels: [@Sendable () -> Void])? {
        lock.lock()
        guard active[key] === group, !group.changed else {
            lock.unlock()
            return nil
        }
        group.changed = true
        active.removeValue(forKey: key)
        let result = (observerID: group.observerID, cancels: group.cancels)
        group.cancels.removeAll()
        lock.unlock()
        return result
    }

    func invalidate() {
        lock.lock()
        isInvalidated = true
        let groups = active.values.map { group -> [@Sendable () -> Void] in
            let cancels = group.cancels
            group.cancels.removeAll()
            return cancels
        }
        active.removeAll()
        lock.unlock()

        for cancels in groups {
            for cancel in cancels {
                cancel()
            }
        }
    }
}
#endif
