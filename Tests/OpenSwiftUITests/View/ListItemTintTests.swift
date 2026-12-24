//
//  ListItemTintTests.swift
//  OpenSwiftUITests

import Foundation
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

#if os(macOS)
import AppKit

@MainActor
private final class IdentityTracker {
    var makeCount = 0
    var view: NSView?
    var stateValue = 0
    var tintColors: [String: Color?] = [:]
}

private struct IdentityMarker: NSViewRepresentable {
    let tracker: IdentityTracker

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        tracker.makeCount += 1
        tracker.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}

@available(macOS 12.0, *)
private struct TintProbe: View {
    let id: String
    let tracker: IdentityTracker
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        tracker.tintColors[id] = tintColor
        return Text(verbatim: id)
    }
}

@available(macOS 12.0, *)
private struct StatefulTintedRow: View {
    let tracker: IdentityTracker
    let onReady: (@escaping (Int) -> Void) -> Void
    @State private var value = 42
    @Environment(\.tintColor) private var tintColor

    var body: some View {
        tracker.stateValue = value
        tracker.tintColors["toggle"] = tintColor
        return IdentityMarker(tracker: tracker)
            .frame(width: 20, height: 20)
            .onAppear {
                onReady { value = $0 }
            }
    }
}

@available(macOS 12.0, *)
private struct ToggleTintList: View {
    let tracker: IdentityTracker
    let onReady: (@escaping (ListItemTint?) -> Void, @escaping (Int) -> Void) -> Void
    @State private var itemTint: ListItemTint? = nil

    var body: some View {
        List {
            StatefulTintedRow(tracker: tracker) { setter in
                onReady({ itemTint = $0 }, setter)
            }
            .listItemTint(itemTint)
        }
        .tint(.green)
    }
}

@MainActor
private func settle(in view: NSView, until condition: () -> Bool) {
    let end = Date().addingTimeInterval(3)
    while !condition() && Date() < end {
        view.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    }
}

@MainActor
private func withHosted<Content: View>(
    _ content: Content,
    check: (NSWindow, NSHostingView<Content>) throws -> Void
) throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 240, height: 200)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    try check(window, host)
}
#endif

@MainActor
@Suite(.serialized)
struct ListItemTintTests {
    @Test
    func factoriesAndTraitDefault() {
        #expect(ListItemTint.fixed(.red).storage == .fixed(.red))
        #expect(ListItemTint.preferred(.blue).storage == .preferred(.blue))
        #expect(ListItemTint.monochrome.storage == .monochrome)
        #expect(ListItemTintTraitKey.defaultValue == nil)
    }

    @Test
    func listItemTintWritesTrait() throws {
        let preferred = Text("Row").listItemTint(.preferred(.green))
        let preferredModifier = try #require(
            preferred as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(preferredModifier.modifier.value?.storage == .preferred(.green))

        let colorView = Text("Row").listItemTint(.orange)
        let colorModifier = try #require(
            colorView as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(colorModifier.modifier.value?.storage == .fixed(.orange))

        let clearedView = Text("Row").listItemTint(nil as ListItemTint?)
        let clearedModifier = try #require(
            clearedView as? ModifiedContent<Text, _TraitWritingModifier<ListItemTintTraitKey>>
        )
        #expect(clearedModifier.modifier.value == nil)
    }

    #if os(macOS)
    @Test
    @available(macOS 12.0, *)
    func listPropagatesItemTintAndPreservesOuterTint() throws {
        let tracker = IdentityTracker()
        let view = List {
            TintProbe(id: "fixed", tracker: tracker)
                .listItemTint(.fixed(.red))
            TintProbe(id: "preferred", tracker: tracker)
                .listItemTint(.preferred(.blue))
            TintProbe(id: "monochrome", tracker: tracker)
                .listItemTint(.monochrome)
            TintProbe(id: "override", tracker: tracker)
                .listItemTint(.purple)
                .listItemTint(.orange)
            TintProbe(id: "cleared", tracker: tracker)
                .listItemTint(nil as ListItemTint?)
                .listItemTint(.orange)
            TintProbe(id: "plain", tracker: tracker)
        }
        .tint(.green)

        try withHosted(view) { _, host in
            settle(in: host) { tracker.tintColors.count == 6 }
            #expect(tracker.tintColors["fixed"] == .some(.red))
            #expect(tracker.tintColors["preferred"] == .some(.blue))
            #expect(tracker.tintColors["monochrome"] == .some(.primary))
            #expect(tracker.tintColors["override"] == .some(.purple))
            #expect(tracker.tintColors["cleared"] == .some(.green))
            #expect(tracker.tintColors["plain"] == .some(.green))
        }
    }

    @Test
    @available(macOS 12.0, *)
    func togglingListItemTintPreservesRowIdentity() throws {
        let tracker = IdentityTracker()
        var setTint: ((ListItemTint?) -> Void)?
        var setRowValue: ((Int) -> Void)?
        let view = ToggleTintList(tracker: tracker) { tintSetter, valueSetter in
            setTint = tintSetter
            setRowValue = valueSetter
        }

        try withHosted(view) { _, host in
            settle(in: host) {
                tracker.makeCount == 1 && setTint != nil && setRowValue != nil && tracker.tintColors["toggle"] == .some(.green)
            }
            let initialView = try #require(tracker.view)
            #expect(tracker.makeCount == 1)
            #expect(tracker.stateValue == 42)
            #expect(tracker.tintColors["toggle"] == .some(.green))

            setRowValue?(99)
            settle(in: host) { tracker.stateValue == 99 }
            #expect(tracker.stateValue == 99)

            setTint?(.fixed(.red))
            settle(in: host) { tracker.tintColors["toggle"] == .some(.red) }
            #expect(tracker.tintColors["toggle"] == .some(.red))
            #expect(tracker.makeCount == 1)
            #expect(tracker.view === initialView)
            #expect(tracker.stateValue == 99)

            setTint?(nil)
            settle(in: host) { tracker.tintColors["toggle"] == .some(.green) }
            #expect(tracker.tintColors["toggle"] == .some(.green))
            #expect(tracker.makeCount == 1)
            #expect(tracker.view === initialView)
            #expect(tracker.stateValue == 99)
        }
    }
    #endif
}
