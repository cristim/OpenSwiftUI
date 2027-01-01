// Copyright (C) 2026 Darling Developers

#if os(macOS)
import AppKit
import Dispatch
public import Foundation
public import OpenSwiftUICore
public import UniformTypeIdentifiers

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Presents a system interface for allowing the user to import an existing file.
    public nonisolated func fileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        fileImporter(
            isPresented: isPresented,
            allowedContentTypes: allowedContentTypes,
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case let .success(urls):
                if let url = urls.first {
                    onCompletion(.success(url))
                }
            case let .failure(error):
                onCompletion(.failure(error))
            }
        }
    }

    /// Presents a system interface for allowing the user to import multiple files.
    public nonisolated func fileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        allowsMultipleSelection: Bool,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View {
        let request = FileImportRequest(
            isPresented: isPresented,
            presented: isPresented.wrappedValue,
            allowedContentTypes: allowedContentTypes,
            allowsMultipleSelection: allowsMultipleSelection,
            onCompletion: onCompletion
        )
        return background {
            FileImporterHost(request: request)
        }
    }
}

@available(OpenSwiftUI_v2_0, *)
struct FileImportRequest {
    var isPresented: Binding<Bool>
    var presented: Bool
    var allowedContentTypes: [UTType]
    var allowsMultipleSelection: Bool
    var onCompletion: (Result<[URL], any Error>) -> Void
}

@available(OpenSwiftUI_v2_0, *)
private struct FileImporterHost: NSViewRepresentable, NonDrawingPlatformView {
    var request: FileImportRequest

    func makeNSView(context: Context) -> FileImporterAnchorView {
        FileImporterAnchorView()
    }

    func updateNSView(_ view: FileImporterAnchorView, context: Context) {
        view.request = request
        view.scheduleUpdate()
    }

    static func dismantleNSView(_ view: FileImporterAnchorView, coordinator: ()) {
        view.request = nil
        view.close()
    }
}

@available(OpenSwiftUI_v2_0, *)
final class FileImporterAnchorView: NSView {
    typealias Answer = (NSApplication.ModalResponse, [URL]) -> Void

    var request: FileImportRequest?
    // Tests answer in place of the user.
    var presenter: ((NSOpenPanel, @escaping Answer) -> Void)?
    private var panel: NSOpenPanel?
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

    /// Forgets the open panel, so that its answer calls nothing.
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
        if window.attachedSheet == nil {
            present(request, in: window)
        }
    }

    private func present(_ request: FileImportRequest, in window: NSWindow) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = request.allowedContentTypes
        panel.allowsMultipleSelection = request.allowsMultipleSelection
        let canChooseDirs = request.allowedContentTypes.contains {
            UTType.folder.conforms(to: $0) || $0.conforms(to: .folder)
        }
        let allDirectoriesOnly = !request.allowedContentTypes.isEmpty && request.allowedContentTypes.allSatisfy {
            $0.conforms(to: .directory) && !$0.conforms(to: .package)
        }
        panel.canChooseDirectories = canChooseDirs
        panel.canChooseFiles = !allDirectoriesOnly
        self.panel = panel
        presentingWindow = window

        let answer: Answer = { [weak self, weak panel] response, urls in
            guard let self, let panel, self.panel === panel else { return }
            self.panel = nil
            self.presentingWindow = nil
            self.receive(response, urls: urls)
        }
        if let presenter {
            presenter(panel, answer)
            return
        }
        panel.beginSheetModal(for: window) { [weak panel] response in
            #if OPENSWIFTUI_DARLING
            // cocotron declares URLs as a method, not a property.
            let urls = panel?.urls() ?? []
            #else
            let urls = panel?.urls ?? []
            #endif
            answer(response, urls)
        }
    }

    private func receive(_ response: NSApplication.ModalResponse, urls: [URL]) {
        guard let request, request.isPresented.wrappedValue else { return }
        let result: Result<[URL], any Error>? = (response == .OK) ? .success(urls) : nil
        finish(result)
    }

    private func finish(_ result: Result<[URL], any Error>?) {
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
