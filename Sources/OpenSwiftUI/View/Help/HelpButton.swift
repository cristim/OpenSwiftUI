//
//  HelpButton.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
public import OpenSwiftUICore

// MARK: - HelpButton

/// The round question mark button that opens a page of a help book.
///
/// Darling's `NSHelpManager` does not open help yet, so a click only logs there.
@available(OpenSwiftUI_v1_0, *)
public struct HelpButton: View {
    var anchor: String
    var book: String

    /// Creates a help button for an anchor in a help book.
    public init(anchor: String, book: String) {
        self.anchor = anchor
        self.book = book
    }

    public var body: some View {
        PlatformHelpButton(anchor: anchor, book: book)
    }
}

// MARK: - PlatformHelpButton

struct PlatformHelpButton: NSViewRepresentable {
    var anchor: String
    // nil searches every help book.
    var book: String?
    var open: (_ anchor: String, _ book: String?) -> Void = { anchor, book in
        NSHelpManager.shared.openHelpAnchor(anchor, inBook: book)
    }

    final class Coordinator: NSObject {
        var parent: PlatformHelpButton

        init(_ parent: PlatformHelpButton) {
            self.parent = parent
        }

        @objc func openHelp(_ sender: Any?) {
            parent.open(parent.anchor, parent.book)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(frame: .zero)
        button.bezelStyle = .helpButton
        button.title = ""
        button.target = context.coordinator
        button.action = #selector(Coordinator.openHelp(_:))
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.parent = self
        button.isEnabled = context.environment.isEnabled
    }
}
#endif
