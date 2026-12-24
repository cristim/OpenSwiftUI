// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import Foundation
public import OpenSwiftUICore

/// A round button with a question mark that opens help.
@available(OpenSwiftUI_v5_0, *)
public nonisolated struct HelpLink: View {
    private let destination: URL

    /// Creates a help button that opens a URL through the `openURL` environment action.
    public init(destination: URL) {
        self.destination = destination
    }

    @MainActor
    public var body: some View {
        AppKitHelpButton(destination: destination)
    }
}

@available(*, unavailable)
extension HelpLink: Sendable {}

private struct AppKitHelpButton: NSViewRepresentable {
    var destination: URL

    func makeNSView(context: Context) -> NSButton {
        let view = NSButton()
        view.bezelStyle = .helpButton
        view.title = ""
        view.target = context.coordinator
        view.action = #selector(Coordinator.open(_:))
        return view
    }

    func updateNSView(_ view: NSButton, context: Context) {
        context.coordinator.url = destination
        context.coordinator.openURL = context.environment.openURL
        view.isEnabled = context.environment.isEnabled
    }

    static func dismantleNSView(_ view: NSButton, coordinator: Coordinator) {
        view.target = nil
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(url: destination)
    }

    final class Coordinator: PlatformViewCoordinator {
        var url: URL
        var openURL: OpenURLAction?

        init(url: URL) {
            self.url = url
        }

        @objc func open(_ sender: NSButton) {
            openURL?(url)
        }
    }
}
#endif
