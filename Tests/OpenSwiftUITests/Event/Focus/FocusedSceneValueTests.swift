//
//  FocusedSceneValueTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenAttributeGraphShims
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

private final class Trigger {
    var change: (() -> Void)?
}

private struct StateRow: View {
    @State private var name = "initial"
    let trigger: Trigger

    var body: some View {
        Color.red.frame(width: 20, height: 20)
            .focusedSceneValue(\.testName, name)
            .onAppear { trigger.change = { name = "changed" } }
    }
}

@MainActor
private func layoutTree(_ view: NSView) {
    view.layoutSubtreeIfNeeded()
    view.subviews.forEach { layoutTree($0) }
}

@MainActor
private struct Fixture<Content: View> {
    let window: NSWindow
    let host: NSHostingView<Content>

    init(rootView: Content) {
        _ = NSApplication.shared
        let frame = CGRect(x: 0, y: 0, width: 200, height: 160)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: rootView)
        Update.ensure { host.viewGraph.addPreference(FocusedValueList.Key.self) }
        host.frame = frame
        window.contentView = host
    }

    var published: (values: FocusedValues, seed: VersionSeed) {
        Update.ensure {
            host.updateGraph()
            let preference = host.viewGraph.preferenceValues()[FocusedValueList.Key.self]
            var values = FocusedValues()
            preference.value.forEach { $0(&values) }
            return (values, preference.seed)
        }
    }

    func settle(until condition: () -> Bool) {
        let end = Date().addingTimeInterval(3)
        repeat {
            layoutTree(host)
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        } while !condition() && Date() < end
    }
}

@MainActor
@Suite(.disabled(if: attributeGraphVendor == .oag), .tags(.aigc))
struct FocusedSceneValueTests {
    @Test
    func chainedKeysBothArriveAndOtherKeysStayNil() {
        let binding = Binding.constant(1)
        let fixture = Fixture(rootView: Color.red.frame(width: 20, height: 20)
            .focusedSceneValue(\.testName, "a")
            .focusedSceneValue(\.testCount, binding))
        defer { fixture.window.close() }

        fixture.settle { fixture.published.values.testCount != nil }
        #expect(fixture.published.values.testName == "a")
        #expect(fixture.published.values.testCount?.wrappedValue == 1)

        let single = Fixture(rootView: Color.red.frame(width: 20, height: 20).focusedSceneValue(\.testName, "a"))
        defer { single.window.close() }
        single.settle { single.published.values.testName != nil }
        #expect(single.published.values.testCount == nil)
    }

    @Test
    func outerAndNestedHostPublishersBothArrive() {
        let fixture = Fixture(rootView: ScrollView {
            Color.red.frame(width: 20, height: 20).focusedSceneValue(\.testName, "nested")
        }
        .focusedSceneValue(\.testCount, .constant(2)))
        defer { fixture.window.close() }

        fixture.settle {
            let values = fixture.published.values
            return values.testName != nil && values.testCount != nil
        }
        #expect(fixture.published.values.testName == "nested")
        #expect(fixture.published.values.testCount?.wrappedValue == 2)
    }

    @Test
    func stateChangeYieldsANewSeed() throws {
        let trigger = Trigger()
        let fixture = Fixture(rootView: StateRow(trigger: trigger))
        defer { fixture.window.close() }

        fixture.settle { fixture.published.values.testName == "initial" && trigger.change != nil }
        let seed = fixture.published.seed
        let change = try #require(trigger.change)
        change()
        fixture.settle { fixture.published.values.testName == "changed" }
        #expect(fixture.published.values.testName == "changed")
        #expect(!fixture.published.seed.matches(seed))
    }
}
#endif
