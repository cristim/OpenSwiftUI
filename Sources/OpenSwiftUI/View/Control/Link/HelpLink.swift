// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import Foundation
public import OpenSwiftUICore

/// A round button with a question mark that opens help.
@available(OpenSwiftUI_v5_0, *)
public nonisolated struct HelpLink: View {
    private enum Target {
        case url(URL)
        case anchor(String)
    }

    private let target: Target

    /// Creates a help button that opens a URL through the `openURL` environment action.
    public init(destination: URL) {
        target = .url(destination)
    }

    /// Creates a help button that opens an anchor in the main bundle's help book.
    ///
    /// The book is the `CFBundleHelpBookName` of the bundle. Darling's `NSHelpManager` does not
    /// open help yet, so a click only logs there.
    public init(anchor: String) {
        target = .anchor(anchor)
    }

    @MainActor
    public var body: some View {
        switch target {
        case let .url(destination): AppKitHelpButton(destination: destination)
        case let .anchor(anchor): Self.anchorButton(anchor, bundle: .main)
        }
    }

    static func anchorButton(_ anchor: String, bundle: Bundle) -> PlatformHelpButton {
        PlatformHelpButton(anchor: anchor, book: bundle.object(forInfoDictionaryKey: "CFBundleHelpBookName") as? String)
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
