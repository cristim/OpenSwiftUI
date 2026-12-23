//
//  StandardObservation.swift
//  OpenSwiftUICore
//

#if OPENSWIFTUI_DARLING_OBSERVATION
import Foundation
import OpenAttributeGraphShims
@_spi(SwiftUI)
import Observation

/// Registers the standard Observation accesses made during an actual evaluation for the current attribute,
/// together with `earlier` ones collected for the same evaluation.
@available(OpenSwiftUI_v5_0, *)
package func withStandardObservation<T>(after earlier: Any? = nil, _ body: () -> T) -> T {
    guard let attribute = AnyAttribute.current, attribute.subgraph2 != nil else {
        return body()
    }
    // A write made by the body must not fire the registration it replaces.
    removeStandardObservation(for: attribute)
    let (value, accesses) = collectStandardObservation(body)
    installStandardObservation(earlier, accesses, for: attribute)
    return value
}

/// The accesses are opaque because their type has the name of one of OpenObservation.
@available(OpenSwiftUI_v5_0, *)
package func collectStandardObservation<T>(_ body: () -> T) -> (value: T, accesses: Any?) {
    let (value, accesses) = Observation._collectObservationAccesses(body)
    return (value, accesses.map { $0 as Any })
}

/// Replaces the registration of `attribute` with one for `accesses`.
@available(OpenSwiftUI_v5_0, *)
package func installStandardObservation(_ accesses: Any?..., for attribute: AnyAttribute) {
    guard let subgraph = attribute.subgraph2 else {
        return
    }
    // A re-entrant evaluation may have registered while the body ran.
    removeStandardObservation(for: attribute)
    let accesses = accesses.compactMap { $0 }
    guard !accesses.isEmpty else {
        return
    }

    let key = AnyWeakAttribute(attribute)
    let graphHost = GraphHost.currentHost
    let observations = graphHost.standardBodyObservations
    let host = WeakUncheckedSendable(graphHost)
    let trackings = accesses.map { ObservationTracking($0 as! ObservationTracking._AccessList) }
    let observerID = subgraph.addObserver { [weak observations] in
        observations?.remove(for: key)?.cancel()
    }
    let registration = StandardBodyObservations.Registration(
        observerID: observerID, cancel: { trackings.forEach { $0.cancel() } }
    )
    observations.install(registration, for: key) {
        for tracking in trackings {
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
}

private func removeStandardObservation(for attribute: AnyAttribute) {
    let observations = GraphHost.currentHost.standardBodyObservations
    guard let previous = observations.remove(for: AnyWeakAttribute(attribute)) else {
        return
    }
    previous.cancel()
    attribute.subgraph2?.removeObserver(previous.observerID)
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
