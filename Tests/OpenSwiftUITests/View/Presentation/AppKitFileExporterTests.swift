//
//  AppKitFileExporterTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Combine
import Foundation
@testable import OpenSwiftUI
import Testing
import UniformTypeIdentifiers

private struct TextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }

    var text: String

    init(_ text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        text = ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

@MainActor
private final class Model: ObservableObject {
    @Published var isShown = true
    @Published var isPresented = false
    @Published var document: TextDocument? = TextDocument("first")
    var results: [Result<URL, any Error>] = []
}

private struct Root: View {
    @ObservedObject var model: Model
    var ignoresReset: Bool

    var body: some View {
        VStack {
            if model.isShown {
                Color.clear.fileExporter(
                    isPresented: ignoresReset ? .constant(model.isPresented) : $model.isPresented,
                    document: model.document,
                    contentType: .plainText,
                    defaultFilename: "Name"
                ) { model.results.append($0) }
            }
        }
    }
}

@MainActor
private func anchor(inside parent: NSView) -> FileExporterAnchorView? {
    if let anchor = parent as? FileExporterAnchorView {
        return anchor
    }
    return parent.subviews.lazy.compactMap { anchor(inside: $0) }.first
}

@MainActor
private final class Harness {
    let model = Model()
    let window: NSWindow
    let host: NSView
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var panels: [NSSavePanel] = []
    var answers: [FileExporterAnchorView.Answer] = []

    init(ignoresReset: Bool = false) async throws {
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Root(model: model, ignoresReset: ignoresReset))
        host.frame = frame
        self.host = host
        window.contentView = host
        window.orderFront(nil)
        try await wait { anchor(inside: host) != nil }
        let view = try #require(anchor(inside: host))
        view.presenter = { [unowned self] panel, answer in
            panels.append(panel)
            answers.append(answer)
        }
    }

    func wait(until condition: () -> Bool) async throws {
        for _ in 0 ..< 100 where !condition() {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    func settle() async throws {
        for _ in 0 ..< 10 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    func present() async throws {
        model.isPresented = true
        try await wait { !answers.isEmpty }
        try #require(!answers.isEmpty)
    }

    var written: String? {
        try? String(contentsOf: url, encoding: .utf8)
    }

    func tearDown() {
        window.close()
        try? FileManager.default.removeItem(at: url)
    }
}

@MainActor
struct AppKitFileExporterTests {
    @Test
    func writesThenResetsThenCompletesOnce() async throws {
        let harness = try await Harness()
        defer { harness.tearDown() }
        try await harness.present()
        #expect(harness.panels.first?.nameFieldStringValue == "Name")
        // The document written is the one there is at the answer.
        harness.model.document = TextDocument("second")
        try await harness.settle()

        harness.answers[0](.OK, harness.url)
        #expect(harness.written == "second")
        #expect(!harness.model.isPresented)
        harness.answers[0](.OK, harness.url)
        try await harness.settle()
        #expect(harness.model.results.count == 1)
        #expect(try harness.model.results.first?.get() == harness.url)
        #expect(harness.answers.count == 1)
    }

    @Test
    func cancelOnlyResetsTheBinding() async throws {
        let harness = try await Harness()
        defer { harness.tearDown() }
        try await harness.present()

        harness.answers[0](.cancel, harness.url)
        #expect(!harness.model.isPresented)
        #expect(harness.model.results.isEmpty)
        #expect(harness.written == nil)
    }

    @Test(arguments: [false, true])
    func missingDocumentFailsOnceWithoutAPanel(ignoresReset: Bool) async throws {
        let harness = try await Harness(ignoresReset: ignoresReset)
        defer { harness.tearDown() }
        harness.model.document = nil
        harness.model.isPresented = true
        try await harness.wait { !harness.model.results.isEmpty }

        // A sheet ending makes the anchor look at the binding again.
        let other = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        other.isReleasedWhenClosed = false
        harness.window.beginSheet(other) { _ in }
        harness.window.endSheet(other)
        try await harness.settle()
        #expect(harness.model.results.count == 1)
        #expect(throws: CocoaError.self) { try harness.model.results.first?.get() }
        #expect(harness.answers.isEmpty)
        #expect(harness.model.isPresented == ignoresReset)
    }

    @Test(arguments: [false, true])
    func answerAfterTheViewOrTheBindingIsGoneIsIgnored(removesView: Bool) async throws {
        let harness = try await Harness()
        defer { harness.tearDown() }
        try await harness.present()
        harness.model.isShown = !removesView
        harness.model.isPresented = removesView
        try await harness.settle()
        harness.model.isShown = true
        harness.model.isPresented = false
        try await harness.settle()
        if removesView {
            let view = try #require(anchor(inside: harness.host))
            view.presenter = { [unowned harness] _, answer in harness.answers.append(answer) }
        }
        harness.model.isPresented = true
        try await harness.wait { harness.answers.count == 2 }
        #expect(harness.answers.count == 2)

        harness.answers[0](.OK, harness.url)
        #expect(harness.written == nil)
        #expect(harness.model.results.isEmpty)
    }

    @Test
    func waitsForAnotherSheetToEnd() async throws {
        let harness = try await Harness()
        defer { harness.tearDown() }
        let other = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        other.isReleasedWhenClosed = false
        harness.window.beginSheet(other) { _ in }
        harness.model.isPresented = true
        try await harness.settle()
        #expect(harness.answers.isEmpty)

        harness.window.endSheet(other)
        try await harness.wait { !harness.answers.isEmpty }
        #expect(harness.answers.count == 1)
    }
}
#endif
