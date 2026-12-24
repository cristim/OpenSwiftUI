//
//  StandardObservation.swift
//  OpenSwiftUICore
//

#if OPENSWIFTUI_DARLING_OBSERVATION
import Foundation
import OpenAttributeGraphShims
@_spi(SwiftUI)
import Observation

/// Registers the standard Observation accesses made during an actual body evaluation.
@available(OpenSwiftUI_v5_0, *)
package func withStandardObservation<T>(_ body: () -> T) -> T {
    guard let attribute = AnyAttribute.current, let subgraph = attribute.subgraph2 else {
        return body()
    }

    let key = AnyWeakAttribute(attribute)
    let graphHost = GraphHost.currentHost
    let observations = graphHost.standardBodyObservations
    let host = WeakUncheckedSendable(graphHost)
    if let previous = observations.remove(for: key) {
        previous.cancel()
        subgraph.removeObserver(previous.observerID)
    }

    let (value, accesses) = Observation._collectObservationAccesses(body)
    if let accesses {
        let tracking = ObservationTracking(accesses)
        let observerID = subgraph.addObserver { [weak observations] in
            observations?.remove(for: key)?.cancel()
        }
        let registration = StandardBodyObservations.Registration(
            observerID: observerID, cancel: { tracking.cancel() }
        )
        observations.install(registration, for: key) {
            ObservationTracking._installTracking(tracking, didSet: { [weak observations, weak registration] tracking in
                Update.ensure {
                    guard let registration,
                          observations?.takeChange(for: key, from: registration) == true else { return }
                    tracking.cancel()
                    guard key.attribute != nil, let host = host.value else { return }
                    host.asyncTransaction(
                        Transaction.current,
                        mutation: InvalidatingGraphMutation(attribute: key),
                        style: isMainThreadOrMainQueue() ? .immediate : .deferred
                    )
                }
            })
        }
    }
    return value
}

package final class StandardBodyObservations: @unchecked Sendable {
    private let lock = NSLock()
    private var active: [AnyWeakAttribute: Registration] = [:]
    private var isInvalidated = false

    final class Registration: @unchecked Sendable {
        let observerID: Int
        let cancel: @Sendable () -> Void
        fileprivate var changed = false

        init(observerID: Int, cancel: @escaping @Sendable () -> Void) {
            self.observerID = observerID
            self.cancel = cancel
        }
    }

    func remove(for key: AnyWeakAttribute) -> Registration? {
        lock.lock()
        defer { lock.unlock() }
        return active.removeValue(forKey: key)
    }

    func install(_ registration: Registration, for key: AnyWeakAttribute, track: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !isInvalidated else { return }
        active[key] = registration
        track()
    }

    func takeChange(for key: AnyWeakAttribute, from registration: Registration) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard active[key] === registration, !registration.changed else { return false }
        registration.changed = true
        return true
    }

    func invalidate() {
        lock.lock()
        isInvalidated = true
        let registrations = active
        active.removeAll()
        lock.unlock()

        for registration in registrations.values {
            registration.cancel()
        }
    }
}
#endif
