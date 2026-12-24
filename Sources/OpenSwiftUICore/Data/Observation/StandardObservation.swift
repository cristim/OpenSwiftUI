//
//  StandardObservation.swift
//  OpenSwiftUICore
//

#if OPENSWIFTUI_DARLING_OBSERVATION
import Foundation
package import OpenAttributeGraphShims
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

/// Identifies which portion of an attribute's standard Observation subscriptions a write owns.
package enum StandardObservationSlot {
    case all
    case properties
    case body
}

/// Collects standard Observation accesses made during `body`, preserving exact throw semantics.
@available(OpenSwiftUI_v5_0, *)
package func _collectStandardObservation<T, E: Error>(
    _ body: () throws(E) -> T
) throws(E) -> (value: T, accessList: StandardObservationAccessList?) {
    let (result, accesses): (Result<T, E>, Observation.ObservationTracking._AccessList?) = Observation._collectObservationAccesses {
        do {
            return .success(try body())
        } catch {
            return .failure(error as! E)
        }
    }
    switch result {
    case let .success(value):
        return (value, accesses.map(StandardObservationAccessList.init))
    case let .failure(error):
        throw error
    }
}

/// Installs or clears standard Observation tracking for `slot` on `attribute`.
package func _installStandardObservation<T>(
    accessList: StandardObservationAccessList?,
    attribute: Attribute<T>,
    slot: StandardObservationSlot = .all
) {
    guard #available(OpenSwiftUI_v5_0, *) else { return }
    let key = AnyWeakAttribute(attribute.identifier)
    let graphHost = attribute.identifier.graph.graphHost()
    let observations = graphHost.standardBodyObservations
    let subgraph = attribute.identifier.subgraph2

    guard let accessList,
          let rawList = accessList.storage as? Observation.ObservationTracking._AccessList else {
        if let cleared = observations.clear(slot: slot, for: key) {
            for cancel in cleared.cancels {
                cancel()
            }
            if let observerID = cleared.observerIDToRemove {
                subgraph?.removeObserver(observerID)
            }
        }
        return
    }

    guard let subgraph else { return }
    let host = WeakUncheckedSendable(graphHost)
    let tracking = Observation.ObservationTracking(rawList)
    let cancel: @Sendable () -> Void = { tracking.cancel() }

    if let outcome = observations.updateExisting(
        cancel: cancel,
        slot: slot,
        for: key,
        track: { group in
            Observation.ObservationTracking._installTracking(
                tracking,
                didSet: makeDidSetHandler(observations: observations, group: group, key: key, host: host)
            )
        }
    ) {
        for oldCancel in outcome {
            oldCancel()
        }
        return
    }

    let newObserverID = subgraph.addObserver { [weak observations] in
        guard let removed = observations?.remove(for: key) else { return }
        for oldCancel in removed.cancels {
            oldCancel()
        }
    }
    let installResult = observations.install(
        cancel: cancel,
        observerID: newObserverID,
        slot: slot,
        for: key,
        track: { group in
            Observation.ObservationTracking._installTracking(
                tracking,
                didSet: makeDidSetHandler(observations: observations, group: group, key: key, host: host)
            )
        }
    )
    if installResult.discardNewObserver {
        subgraph.removeObserver(newObserverID)
    }
    for oldCancel in installResult.oldCancels {
        oldCancel()
    }
    if installResult.cancelledImmediately {
        cancel()
    }
}

@available(OpenSwiftUI_v5_0, *)
private func makeDidSetHandler(
    observations: StandardBodyObservations,
    group: StandardBodyObservations.Group,
    key: AnyWeakAttribute,
    host: WeakUncheckedSendable<GraphHost>
) -> @Sendable (Observation.ObservationTracking) -> Void {
    { [weak observations, weak group] _ in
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
}

/// Registers the standard Observation accesses made during an actual body evaluation.
@available(OpenSwiftUI_v5_0, *)
package func withStandardObservation<T>(_ body: () -> T) -> T {
    guard let attribute = AnyAttribute.current else {
        return body()
    }
    let (value, accessList) = _collectStandardObservation(body)
    _installStandardObservation(
        accessList: accessList,
        attribute: Attribute<Void>(identifier: attribute),
        slot: .body
    )
    return value
}

package final class StandardBodyObservations: @unchecked Sendable {
    private let lock = NSLock()
    private var active: [AnyWeakAttribute: Group] = [:]
    private var isInvalidated = false

    final class Group: @unchecked Sendable {
        let observerID: Int
        var propertyCancel: (@Sendable () -> Void)?
        var bodyCancel: (@Sendable () -> Void)?
        fileprivate var changed = false

        init(observerID: Int) {
            self.observerID = observerID
        }

        fileprivate func replace(slot: StandardObservationSlot, with newCancel: (@Sendable () -> Void)?) -> [@Sendable () -> Void] {
            var old: [@Sendable () -> Void] = []
            switch slot {
            case .all:
                if let propertyCancel { old.append(propertyCancel) }
                if let bodyCancel { old.append(bodyCancel) }
                propertyCancel = nil
                bodyCancel = newCancel
            case .properties:
                if let propertyCancel { old.append(propertyCancel) }
                propertyCancel = newCancel
            case .body:
                if let bodyCancel { old.append(bodyCancel) }
                bodyCancel = newCancel
            }
            return old
        }

        fileprivate var isEmpty: Bool {
            propertyCancel == nil && bodyCancel == nil
        }

        fileprivate func takeAllCancels() -> [@Sendable () -> Void] {
            var cancels: [@Sendable () -> Void] = []
            if let propertyCancel { cancels.append(propertyCancel) }
            if let bodyCancel { cancels.append(bodyCancel) }
            propertyCancel = nil
            bodyCancel = nil
            return cancels
        }
    }

    func remove(for key: AnyWeakAttribute) -> (observerID: Int, cancels: [@Sendable () -> Void])? {
        lock.lock()
        guard let group = active.removeValue(forKey: key) else {
            lock.unlock()
            return nil
        }
        let result = (observerID: group.observerID, cancels: group.takeAllCancels())
        lock.unlock()
        return result
    }

    func clear(slot: StandardObservationSlot, for key: AnyWeakAttribute) -> (observerIDToRemove: Int?, cancels: [@Sendable () -> Void])? {
        lock.lock()
        guard let group = active[key] else {
            lock.unlock()
            return nil
        }
        let cancels = group.replace(slot: slot, with: nil)
        let observerIDToRemove: Int?
        if group.isEmpty {
            active.removeValue(forKey: key)
            observerIDToRemove = group.observerID
        } else {
            observerIDToRemove = nil
        }
        lock.unlock()
        return (observerIDToRemove: observerIDToRemove, cancels: cancels)
    }

    func updateExisting(
        cancel: @escaping @Sendable () -> Void,
        slot: StandardObservationSlot,
        for key: AnyWeakAttribute,
        track: (Group) -> Void
    ) -> [@Sendable () -> Void]? {
        lock.lock()
        guard !isInvalidated else {
            lock.unlock()
            return [cancel]
        }
        guard let group = active[key], !group.changed else {
            lock.unlock()
            return nil
        }
        let oldCancels = group.replace(slot: slot, with: cancel)
        track(group)
        lock.unlock()
        return oldCancels
    }

    func install(
        cancel: @escaping @Sendable () -> Void,
        observerID: Int,
        slot: StandardObservationSlot,
        for key: AnyWeakAttribute,
        track: (Group) -> Void
    ) -> (discardNewObserver: Bool, oldCancels: [@Sendable () -> Void], cancelledImmediately: Bool) {
        lock.lock()
        guard !isInvalidated else {
            lock.unlock()
            return (discardNewObserver: true, oldCancels: [], cancelledImmediately: true)
        }
        let group: Group
        let discardNewObserver: Bool
        if let existing = active[key], !existing.changed {
            group = existing
            discardNewObserver = true
        } else {
            group = Group(observerID: observerID)
            active[key] = group
            discardNewObserver = false
        }
        let oldCancels = group.replace(slot: slot, with: cancel)
        track(group)
        lock.unlock()
        return (discardNewObserver: discardNewObserver, oldCancels: oldCancels, cancelledImmediately: false)
    }

    func takeChange(for key: AnyWeakAttribute, from group: Group) -> (observerID: Int, cancels: [@Sendable () -> Void])? {
        lock.lock()
        guard active[key] === group, !group.changed else {
            lock.unlock()
            return nil
        }
        group.changed = true
        active.removeValue(forKey: key)
        let result = (observerID: group.observerID, cancels: group.takeAllCancels())
        lock.unlock()
        return result
    }

    func invalidate() {
        lock.lock()
        isInvalidated = true
        let groups = active.values.map { $0.takeAllCancels() }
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
