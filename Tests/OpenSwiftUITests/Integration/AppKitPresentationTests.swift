// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import OpenSwiftUI
import Testing

@MainActor
private final class Model {
    var isPresented = true
    var modes: [Binding<PresentationMode>] = []
    var binding: Binding<Bool> { Binding(get: { self.isPresented }, set: { self.isPresented = $0 }) }
}

private struct ModeReader: View {
    @Environment(\.presentationMode) private var mode
    let model: Model

    var body: some View {
        model.modes.append(mode)
        return Color.red.frame(width: 120, height: 80)
    }
}

@MainActor
private func wait(until condition: () -> Bool) {
    let end = Date(timeIntervalSinceNow: 5)
    while !condition(), Date() < end {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
    }
}

/// Shows `content` in a window and passes its sheet to `check`.
@MainActor
private func withSheet<Content: View>(_ content: Content, check: (NSWindow, NSWindow) throws -> Void) throws {
    _ = NSApplication.shared
    let frame = CGRect(x: 0, y: 0, width: 400, height: 300)
    let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: content)
    window.orderFront(nil)
    defer {
        window.attachedSheet.map { window.endSheet($0) }
        window.close()
    }
    window.contentView?.layoutSubtreeIfNeeded()
    wait { window.attachedSheet != nil }
    try check(window, #require(window.attachedSheet))
}

@available(macOS 15.0, *)
private struct WideSizing: PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: root.sizeThatFits(.unspecified).width * 2, height: nil)
    }
}

@MainActor
@Suite(.serialized)
struct AppKitPresentationTests {
    @Test
    func presentationModeDismissesItsSheet() throws {
        let model = Model()
        let content = Color.blue.sheet(isPresented: model.binding) { ModeReader(model: model) }
        try withSheet(content) { window, _ in
            let mode = try #require(model.modes.last)
            #expect(mode.wrappedValue.isPresented)
            mode.wrappedValue.dismiss()
            wait { window.attachedSheet == nil }
            #expect(window.attachedSheet == nil)
            #expect(!model.isPresented)
        }
    }

    @Test
    func presentationModeOutsideASheetIsNotPresented() throws {
        let model = Model()
        let host = NSHostingView(rootView: ModeReader(model: model))
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
        host.layoutSubtreeIfNeeded()
        let mode = try #require(model.modes.last)
        #expect(!mode.wrappedValue.isPresented)
        mode.wrappedValue.dismiss()
        #expect(!mode.wrappedValue.isPresented)
    }

    @Test
    @available(macOS 15.0, *)
    func fittedSheetHasTheIdealSizeOfItsContent() throws {
        let content = Color.blue.sheet(isPresented: Model().binding) {
            Color.red.frame(width: 120, height: 80).presentationSizing(.fitted)
        }
        try withSheet(content) { _, sheet in
            #expect(sheet.contentView?.frame.size == CGSize(width: 120, height: 80))
        }
    }

    @Test
    @available(macOS 15.0, *)
    func customSizingDecidesAndMissingLengthsAreIdeal() throws {
        let content = Color.blue.sheet(isPresented: Model().binding) {
            VStack { Color.red.frame(width: 120, height: 80).presentationSizing(WideSizing()) }
        }
        try withSheet(content) { _, sheet in
            #expect(sheet.contentView?.frame.size == CGSize(width: 240, height: 80))
        }
    }
}
#endif
