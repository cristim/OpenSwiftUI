//
//  StandardObservationTests.swift
//  OpenSwiftUICoreTests

#if OPENSWIFTUI_DARLING_OBSERVATION
import Observation
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@Suite("StandardObservation Tests")
struct StandardObservationTests {
    @available(macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, *)
    @Observation.Observable
    final class Model {
        var value: Int = 0
    }

    @MainActor
    @available(macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, *)
    @Test("_withObservation tracks standard Observation property access on GraphHost")
    func withObservationTracksStandardObservable() {
        let model = Model()
        let host = GraphHost(data: .init())
        host.rootSubgraph.apply {
            let attribute = Attribute(value: 0)
            let result = _withObservation(attribute: attribute) {
                model.value + 1
            }
            #expect(result == 1)
            #expect(!host.hasPendingTransactions)
        }
        model.value = 2
        #expect(host.hasPendingTransactions)
    }

    @MainActor
    @available(macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, *)
    @Test("replacing false merges nested standard Observation accesses without dropping earlier ones")
    func mergePreservesEarlierAccesses() {
        let first = Model()
        let second = Model()
        let host = GraphHost(data: .init())
        host.rootSubgraph.apply {
            let attribute = Attribute(value: 0)
            _ = _withObservation(attribute: attribute, replacing: true) {
                first.value
            }
            _ = _withObservation(attribute: attribute, replacing: false) {
                second.value
            }
            // Empty non-replacing update must keep both earlier subscriptions alive.
            _withObservation(attribute: attribute, replacing: false) {}
            #expect(!host.hasPendingTransactions)
        }
        first.value = 1
        #expect(host.hasPendingTransactions)
    }

    @MainActor
    @available(macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, *)
    @Test("replacing true with empty accesses clears previous standard Observation subscription")
    func replacingEmptyClearsSubscription() {
        let model = Model()
        let host = GraphHost(data: .init())
        host.rootSubgraph.apply {
            let attribute = Attribute(value: 0)
            _ = _withObservation(attribute: attribute, replacing: true) {
                model.value
            }
            _withObservation(attribute: attribute, replacing: true) {}
            #expect(!host.hasPendingTransactions)
        }
        model.value = 1
        #expect(!host.hasPendingTransactions)
    }

    @MainActor
    @available(macOS 14.0, iOS 17.0, tvOS 17.0, watchOS 10.0, *)
    @Test("captured standard Observation lists install cleanly onto child attribute")
    func captureAndInstallTracksMutation() {
        let first = Model()
        let second = Model()
        let host = GraphHost(data: .init())
        let (sum, captured) = _captureStandardObservation {
            let (a, _) = _withObservation { first.value }
            let (b, _) = _withObservation { second.value }
            return a + b
        }
        #expect(sum == 0)
        #expect(captured.count == 2)
        host.rootSubgraph.apply {
            let attribute = Attribute(value: 0)
            _installStandardObservation(accessLists: captured, attribute: attribute, replacing: true)
            #expect(!host.hasPendingTransactions)
        }
        second.value = 5
        #expect(host.hasPendingTransactions)
    }
}
#endif
