//
//  LazyState2Tests.swift
//  OpenSwiftUITests

import OpenAttributeGraphShims
@_spi(Private) @testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly) @testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private final class Source {
    var evaluations = 0

    func next() -> Int {
        evaluations += 1
        return 41 + evaluations
    }
}

@available(OpenSwiftUI_v6_0, *)
private protocol Subject {
    init(_ source: Source)

    var value: Int { get nonmutating set }

    var binding: Binding<Int> { get }
}

// The padding keeps the property under test away from offset 0.
@available(OpenSwiftUI_v6_0, *)
private struct Direct: Subject {
    let padding = 0
    @LazyState2 private var state: Int

    init(_ source: Source) {
        _state = LazyState2(wrappedValue: source.next())
    }

    var value: Int {
        get { state }
        nonmutating set { state = newValue }
    }

    var binding: Binding<Int> { $state }
}

@available(OpenSwiftUI_v6_0, *)
private struct Nested: Subject {
    private struct Wrapper: DynamicProperty {
        @LazyState2 var state: Int

        init(_ source: Source) {
            _state = LazyState2(wrappedValue: source.next())
        }
    }

    let padding = 0
    private var wrapper: Wrapper

    init(_ source: Source) {
        wrapper = Wrapper(source)
    }

    var value: Int {
        get { wrapper.state }
        nonmutating set { wrapper.state = newValue }
    }

    var binding: Binding<Int> { wrapper.$state }
}

private struct Evaluate<Value>: Rule {
    let body: () -> Value

    var value: Value { body() }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct LazyState2Tests {
    @available(OpenSwiftUI_v6_0, *)
    @Test
    func installedPropertyKeepsWrites() {
        checkInstalled(Direct.self)
    }

    @available(OpenSwiftUI_v6_0, *)
    @Test
    func nestedPropertyKeepsWrites() {
        checkInstalled(Nested.self)
    }

    @available(OpenSwiftUI_v6_0, *)
    @Test
    func nilLiteralDefault() {
        let state = LazyState2<Int?>()

        #expect(state.wrappedValue == nil)
    }

    @available(OpenSwiftUI_v6_0, *)
    private func checkInstalled<S: Subject>(_: S.Type) {
        let source = Source()
        Update.perform {
            let graph = ViewGraph(rootViewType: EmptyView.self)
            graph.setRootView(EmptyView())
            graph.globalSubgraph.apply {
                var inputs = graph.graphInputs
                var buffer = _DynamicPropertyBuffer(
                    fields: DynamicPropertyCache.fields(of: S.self),
                    container: _GraphValue(Attribute(value: S(source))),
                    inputs: &inputs
                )
                defer { buffer.destroy() }
                var installed: S?
                var changes: [Bool] = []
                // Like a view body: each evaluation updates a fresh copy.
                let links = Attribute(Evaluate {
                    var subject = S(source)
                    let changed = withUnsafeMutablePointer(to: &subject) { pointer in
                        buffer.update(container: UnsafeMutableRawPointer(pointer), phase: .init())
                    }
                    installed = subject
                    changes.append(changed)
                    return changes.count
                })
                func render() -> S {
                    _ = links.value
                    return installed!
                }
                // A read during a graph update marks the location as read.
                func trackedRead(_ subject: S) -> Int {
                    Attribute(Evaluate { subject.value }).value
                }

                #expect(source.evaluations == 0)
                var subject = render()
                #expect(source.evaluations == 1)
                #expect(trackedRead(subject) == 42)

                subject.value = 7
                graph.flushTransactions()
                subject = render()
                #expect(changes == [true, true])
                #expect(trackedRead(subject) == 7)

                subject.binding.wrappedValue = 9
                graph.flushTransactions()
                subject = render()
                #expect(changes == [true, true, true])
                #expect(trackedRead(subject) == 9)
                #expect(source.evaluations == 1)
            }
        }
    }
}
