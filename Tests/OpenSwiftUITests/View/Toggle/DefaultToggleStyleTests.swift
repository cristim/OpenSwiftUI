// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

// Measured on macOS 26 with NSHostingView: a toggle without a style is a checkbox, also in a form, a list
// and a group box; a switch in a grouped form; and a button in a toolbar, also in a stack or a group box there.
@MainActor
@Suite(.serialized)
struct DefaultToggleStyleTests {
    private var toggle: Toggle<some View> {
        Toggle(isOn: .constant(true)) { Color.red.frame(width: 60, height: 10) }
    }

    @Test
    func aToggleIsACheckbox() {
        #expect(controls(in: toggle) == ["checkbox"])
        #expect(controls(in: toggle.toggleStyle(.automatic)) == ["checkbox"])
        #expect(controls(in: Form { toggle }) == ["checkbox"])
        #expect(controls(in: GroupBox { toggle }) == ["checkbox"])
        #expect(size(of: toggle) == size(of: toggle.toggleStyle(.checkbox)))
    }

    @Test
    func aToggleInAGroupedFormIsASwitch() {
        #expect(controls(in: Form { toggle }.formStyle(.grouped)) == ["switch"])
        #expect(controls(in: Form { HStack { toggle } }.formStyle(.grouped)) == ["switch"])
        #expect(controls(in: Form { toggle.toggleStyle(.checkbox) }.formStyle(.grouped)) == ["checkbox"])
    }

    @Test
    func aToggleInAToolbarIsAButton() {
        let button = size(of: toggle.toggleStyle(.button).styleContext(.toolbar))
        #expect(size(of: toggle.styleContext(.toolbar)) == button)
        #expect(size(of: HStack { toggle }.styleContext(.toolbar)) == button)
        #expect(controls(in: toggle.styleContext(.toolbar)) == [])
        #expect(controls(in: GroupBox { toggle }.styleContext(.toolbar)) == [])
        #expect(controls(in: toggle.toggleStyle(.checkbox).styleContext(.toolbar)) == ["checkbox"])
        #expect(controls(in: toggle.toggleStyle(.switch).styleContext(.toolbar)) == ["switch"])
    }

    @Test
    func theCheckboxChangesTheToggle() throws {
        var isOn = false
        let binding = Binding(get: { isOn }, set: { isOn = $0 })
        let root = host(Toggle(isOn: binding) { Color.red.frame(width: 60, height: 10) })
        let checkbox = try #require(views(in: root).lazy.compactMap { $0 as? NSButton }.first)
        #expect(checkbox.state == .off)
        withExtendedLifetime(root) { checkbox.performClick(nil) }
        #expect(isOn)
    }

    private func host<Content: View>(_ view: Content) -> NSView {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 400, height: 200)
        host.layoutSubtreeIfNeeded()
        return host
    }

    private func views(in view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap { views(in: $0) }
    }

    private func controls<Content: View>(in view: Content) -> [String] {
        views(in: host(view)).compactMap { $0 is NSSwitch ? "switch" : $0 is NSButton ? "checkbox" : nil }
    }

    private func size<Content: View>(of view: Content) -> CGSize {
        _ = NSApplication.shared
        return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 400, height: 200))
    }
}
#endif
