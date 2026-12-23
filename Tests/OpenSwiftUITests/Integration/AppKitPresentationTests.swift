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

/// Sheets are presented from the main queue, which a nested run loop in a test does not drain.
@MainActor
private func wait(until condition: () -> Bool) async throws {
    let end = Date(timeIntervalSinceNow: 5)
    while !condition(), Date() < end {
        try await Task.sleep(nanoseconds: 20_000_000)
    }
}

/// Shows `content` in a window and passes its sheet to `check`.
@MainActor
private func withSheet<Content: View>(
    _ content: Content,
    check: @MainActor (NSWindow, NSWindow) async throws -> Void
) async throws {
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
    try await wait { window.attachedSheet != nil }
    let sheet = try #require(window.attachedSheet)
    try await check(window, sheet)
}

@available(macOS 15.0, *)
private struct WideSizing: PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: root.sizeThatFits(.unspecified).width * 2, height: nil)
    }
}

@available(macOS 15.0, *)
private struct NarrowSizing: PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 200, height: nil)
    }
}

private struct UncheckedMode: @unchecked Sendable {
    let binding: Binding<PresentationMode>
}

@MainActor
@Suite(.serialized)
struct AppKitPresentationTests {
    @Test
    func presentationModeDismissesItsSheet() async throws {
        let model = Model()
        let content = Color.blue.sheet(isPresented: model.binding) { ModeReader(model: model) }
        try await withSheet(content) { window, _ in
            let mode = try #require(model.modes.last)
            #expect(mode.wrappedValue.isPresented)
            mode.wrappedValue.dismiss()
            try await wait { window.attachedSheet == nil && !model.isPresented }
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
    func fittedSheetHasTheIdealSizeOfItsContent() async throws {
        let content = Color.blue.sheet(isPresented: Model().binding) {
            Color.red.frame(width: 120, height: 80).presentationSizing(.fitted)
        }
        try await withSheet(content) { _, sheet in
            #expect(sheet.contentView?.frame.size == CGSize(width: 120, height: 80))
        }
    }

    @Test
    @available(macOS 15.0, *)
    func aSizingProposesASizeToTheContent() async throws {
        let flexible = Color.blue.sheet(isPresented: Model().binding) {
            Color.red.frame(minWidth: 10, idealWidth: 120, maxWidth: .infinity).frame(height: 80)
                .presentationSizing(WideSizing())
        }
        try await withSheet(flexible) { _, sheet in
            #expect(sheet.contentView?.frame.size == CGSize(width: 240, height: 80))
        }
        let fixed = Color.blue.sheet(isPresented: Model().binding) {
            Color.red.frame(width: 120, height: 80).presentationSizing(WideSizing())
        }
        try await withSheet(fixed) { _, sheet in
            #expect(sheet.contentView?.frame.size == CGSize(width: 120, height: 80))
        }
    }

    @Test
    @available(macOS 15.0, *)
    func theHeightFollowsTheProposedWidth() async throws {
        let shape = Color.blue.sheet(isPresented: Model().binding) {
            Color.red.aspectRatio(2, contentMode: .fit).presentationSizing(NarrowSizing())
        }
        try await withSheet(shape) { _, sheet in
            #expect(sheet.contentView?.frame.size == CGSize(width: 200, height: 100))
        }
        let text = Text(verbatim: Array(repeating: "word", count: 60).joined(separator: " "))
        let wrapped = NSHostingView(rootView: text.frame(width: 200)).fittingSize
        let paragraph = Color.blue.sheet(isPresented: Model().binding) { text.presentationSizing(NarrowSizing()) }
        #expect(wrapped.height > 40)
        try await withSheet(paragraph) { _, sheet in
            sheet.updateConstraintsIfNeeded()
            sheet.contentView?.layoutSubtreeIfNeeded()
            #expect(sheet.contentView?.frame.height == wrapped.height)
            #expect((sheet.contentView?.frame.width ?? .infinity) <= 200)
        }
    }

    @Test
    func aBackgroundThreadCanDismiss() async throws {
        let model = Model()
        let content = Color.blue.sheet(isPresented: model.binding) { ModeReader(model: model) }
        try await withSheet(content) { window, _ in
            let mode = UncheckedMode(binding: try #require(model.modes.last))
            await Task.detached { mode.binding.wrappedValue.dismiss() }.value
            try await wait { window.attachedSheet == nil && !model.isPresented }
            #expect(window.attachedSheet == nil)
        }
    }
}
#endif
