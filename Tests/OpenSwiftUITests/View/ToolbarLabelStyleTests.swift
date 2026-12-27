// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

// macOS 26 lays out a label without a style in a toolbar item like `.iconOnly`, also as the label
// of a button, a toggle, a segment or a menu, and like `.titleAndIcon` as an option of a menu picker.
@MainActor
@Suite(.serialized)
struct ToolbarLabelStyleTests {
    private var label: some View {
        Label {
            Color.blue.frame(width: 40, height: 20)
        } icon: {
            Color.red.frame(width: 24, height: 20)
        }
    }

    @Test
    func aLabelInAToolbarShowsItsIcon() {
        #expect(size(of: label.styleContext(.toolbar)) == CGSize(width: 24, height: 20))
        #expect(size(of: HStack { label }.styleContext(.toolbar)) == CGSize(width: 24, height: 20))
        #expect(size(of: label).width >= 64)
    }

    @Test
    func anExplicitStyleWins() {
        #expect(size(of: label.labelStyle(.titleAndIcon).styleContext(.toolbar)) == size(of: label))
        #expect(size(of: label.labelStyle(.titleOnly).styleContext(.toolbar)) == CGSize(width: 40, height: 20))
    }

    @Test
    func labelsOfControlsShowTheirIcons() {
        expectIconOnly(Button {} label: { label })
        expectIconOnly(Toggle(isOn: .constant(true)) { label }.toggleStyle(.checkbox))
        expectIconOnly(Menu { Text("Item") } label: { label })
        expectIconOnly(picker.pickerStyle(.segmented))
    }

    @Test
    func aMenuPickerKeepsTheTitles() {
        let menu = picker.pickerStyle(.menu)
        #expect(size(of: menu.styleContext(.toolbar)) == size(of: menu.labelStyle(.titleAndIcon).styleContext(.toolbar)))
        #expect(size(of: menu.styleContext(.toolbar)) != size(of: menu.labelStyle(.iconOnly).styleContext(.toolbar)))
    }

    private var picker: some View {
        Picker("Picker", selection: .constant(1)) {
            label.tag(1)
            label.tag(2)
        }
    }

    private func expectIconOnly<Content: View>(
        _ view: Content, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let inToolbar = size(of: view.styleContext(.toolbar))
        #expect(inToolbar == size(of: view.labelStyle(.iconOnly).styleContext(.toolbar)), sourceLocation: sourceLocation)
        #expect(inToolbar.width < size(of: view).width, sourceLocation: sourceLocation)
    }

    private func size<Content: View>(of view: Content) -> CGSize {
        _ = NSApplication.shared
        return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 600, height: 200))
    }
}
#endif
