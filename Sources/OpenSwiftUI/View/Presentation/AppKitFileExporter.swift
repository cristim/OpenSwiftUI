// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
import Dispatch
public import Foundation
public import OpenSwiftUICore
public import UniformTypeIdentifiers

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Presents a save panel while the binding is true and writes the document where the user says.
    public nonisolated func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>,
        document: D?,
        contentType: UTType,
        defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        let request = FileExportRequest(
            isPresented: isPresented,
            presented: isPresented.wrappedValue,
            contentType: contentType,
            defaultFilename: defaultFilename,
            write: document.map { document in
                { url in writeDocument(document, contentType: contentType, to: url) }
            },
            onCompletion: onCompletion
        )
        return background {
            FileExporterHost(request: request)
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
struct FileExportRequest {
    var isPresented: Binding<Bool>
    var presented: Bool
    var contentType: UTType
    var defaultFilename: String?
    var write: ((URL) -> Result<URL, any Error>)?
    var onCompletion: (Result<URL, any Error>) -> Void
}

@available(OpenSwiftUI_v2_0, *)
private struct FileExporterHost: NSViewRepresentable, NonDrawingPlatformView {
    var request: FileExportRequest

    func makeNSView(context: Context) -> FileExporterAnchorView {
        FileExporterAnchorView()
    }

    func updateNSView(_ view: FileExporterAnchorView, context: Context) {
        view.request = request
        view.scheduleUpdate()
    }

    static func dismantleNSView(_ view: FileExporterAnchorView, coordinator: ()) {
        view.request = nil
        view.close()
    }
}

@available(OpenSwiftUI_v2_0, *)
final class FileExporterAnchorView: NSView {
    typealias Answer = (NSApplication.ModalResponse, URL?) -> Void

    var request: FileExportRequest?
    // Tests answer in place of the user.
    var presenter: ((NSSavePanel, @escaping Answer) -> Void)?
    private var panel: NSSavePanel?
    private weak var presentingWindow: NSWindow?
    private var updateScheduled = false
    private var waitsForReset = false

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        NotificationCenter.default.removeObserver(self, name: NSWindow.didEndSheetNotification, object: window)
        if newWindow !== window {
            close()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            NotificationCenter.default.addObserver(
                self, selector: #selector(sheetEnded(_:)),
                name: NSWindow.didEndSheetNotification, object: window
            )
        }
        scheduleUpdate()
    }

    @objc private func sheetEnded(_ notification: Notification) {
        scheduleUpdate()
    }

    func scheduleUpdate() {
        guard !updateScheduled else { return }
        updateScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.updateScheduled = false
            self.updatePresentation()
        }
    }

    /// Forgets the open panel, so that its answer writes and calls nothing.
    func close() {
        guard let panel else { return }
        self.panel = nil
        let window = presentingWindow
        presentingWindow = nil
        // Teardown of the view calls this, so the sheet ends afterwards.
        DispatchQueue.main.async { if window?.attachedSheet === panel { window?.endSheet(panel) } }
    }

    private func updatePresentation() {
        guard let request, request.presented, request.isPresented.wrappedValue else {
            waitsForReset = false
            close()
            return
        }
        guard let window, panel == nil, !waitsForReset else { return }
        if request.write == nil {
            finish(.failure(CocoaError(.fileWriteUnknown)))
        } else if window.attachedSheet == nil {
            present(request, in: window)
        }
    }

    private func present(_ request: FileExportRequest, in window: NSWindow) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [request.contentType]
        if let name = request.defaultFilename {
            panel.nameFieldStringValue = name
        }
        self.panel = panel
        presentingWindow = window

        let answer: Answer = { [weak self, weak panel] response, url in
            guard let self, let panel, self.panel === panel else { return }
            self.panel = nil
            self.presentingWindow = nil
            self.receive(response, url: url)
        }
        if let presenter {
            presenter(panel, answer)
            return
        }
        panel.beginSheetModal(for: window) { [weak panel] response in
            #if OPENSWIFTUI_DARLING
            // cocotron declares URL as a method, not a property.
            answer(response, panel?.url())
            #else
            answer(response, panel?.url)
            #endif
        }
    }

    // The request is the latest one, so the document is the one there is now.
    private func receive(_ response: NSApplication.ModalResponse, url: URL?) {
        guard let request, request.isPresented.wrappedValue else { return }
        var result: Result<URL, any Error>?
        if response == .OK {
            result = url.flatMap { request.write?($0) } ?? .failure(CocoaError(.fileWriteUnknown))
        }
        finish(result)
    }

    private func finish(_ result: Result<URL, any Error>?) {
        guard let request else { return }
        request.isPresented.wrappedValue = false
        // A binding that ignores the write must not present again.
        waitsForReset = request.isPresented.wrappedValue
        if let result {
            request.onCompletion(result)
        }
    }
}
#endif
