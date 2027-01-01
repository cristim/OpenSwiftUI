//
//  ShareLink.swift
//  OpenSwiftUI

#if os(macOS)
import AppKit
public import CoreTransferable
public import Foundation
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
public import OpenSwiftUICore

/// A view that controls a sharing presentation.
///
/// Pressing the link shows the system share picker with the items.
///
///     ShareLink("Share the page", item: URL(string: "https://example.com")!)
///
@available(OpenSwiftUI_v4_0, *)
public nonisolated struct ShareLink<Data, PreviewImage, PreviewIcon, Label>: View
where Data: RandomAccessCollection, PreviewImage: Transferable, PreviewIcon: Transferable, Label: View,
    Data.Element: Transferable {
    let items: Data
    // GUESS: AppKit's picker has no place for a message, so it is only kept.
    let subject: Text?
    let message: Text?
    let label: Label

    @Environment(\.self) private var environment
    @State private var presenter = SharingPickerPresenter()

    nonisolated init(items: Data, subject: Text?, message: Text?, label: Label) {
        self.items = items
        self.subject = subject
        self.message = message
        self.label = label
    }

    @MainActor
    public var body: some View {
        let subject = subject?.resolveString(in: environment)
        Button {
            presenter.present(sharingItems(items), subject: subject)
        } label: {
            label
        }
        .background { SharingPickerAnchor(presenter: presenter) }
    }
}

@available(*, unavailable)
extension ShareLink: Sendable {}

@available(OpenSwiftUI_v4_0, *)
extension ShareLink where PreviewImage == Never, PreviewIcon == Never {
    /// Creates a share link with a custom label that shares a URL.
    nonisolated public init(
        item: URL, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) where Data == CollectionOfOne<URL> {
        self.init(items: CollectionOfOne(item), subject: subject, message: message, label: label())
    }

    /// Creates a share link with a custom label that shares URLs.
    nonisolated public init(
        items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label
    ) where Data.Element == URL {
        self.init(items: items, subject: subject, message: message, label: label())
    }
}

@available(OpenSwiftUI_v4_0, *)
extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel {
    /// Creates a share link with the default label that shares a URL.
    nonisolated public init(item: URL, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<URL> {
        self.init(items: CollectionOfOne(item), subject: subject, message: message, label: .init(title: nil))
    }

    /// Creates a share link with a localized title that shares a URL.
    nonisolated public init(_ titleKey: LocalizedStringKey, item: URL, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<URL> {
        let label = DefaultShareLinkLabel(title: Text(titleKey))
        self.init(items: CollectionOfOne(item), subject: subject, message: message, label: label)
    }

    /// Creates a share link with a title that shares a URL.
    @_disfavoredOverload
    nonisolated public init<S>(_ title: S, item: URL, subject: Text? = nil, message: Text? = nil)
    where S: StringProtocol, Data == CollectionOfOne<URL> {
        let label = DefaultShareLinkLabel(title: Text(title))
        self.init(items: CollectionOfOne(item), subject: subject, message: message, label: label)
    }

    /// Creates a share link with the default label that shares URLs.
    nonisolated public init(items: Data, subject: Text? = nil, message: Text? = nil) where Data.Element == URL {
        self.init(items: items, subject: subject, message: message, label: .init(title: nil))
    }
}

/// The default label of a share link: a title with the share symbol.
// GUESS: without a title it uses "Share" and the `square.and.arrow.up` symbol.
@available(OpenSwiftUI_v4_0, *)
public nonisolated struct DefaultShareLinkLabel: View {
    let title: Text?

    nonisolated init(title: Text?) {
        self.title = title
    }

    @MainActor
    public var body: some View {
        Label {
            title ?? Text("Share")
        } icon: {
            Image(systemName: "square.and.arrow.up")
        }
    }
}

@available(*, unavailable)
extension DefaultShareLinkLabel: Sendable {}

// URLs and strings go to the pasteboard as they are; anything else exports
// itself through its transfer representation when a service asks for it.
@available(OpenSwiftUI_v4_0, *)
@MainActor
func sharingItems<Data>(_ data: Data) -> [Any] where Data: Collection, Data.Element: Transferable {
    data.map { item -> Any in
        if let url = item as? URL {
            return url as NSURL
        }
        if let string = item as? String {
            return string as NSString
        }
        let provider = NSItemProvider()
        provider.register(item)
        return provider
    }
}

@MainActor
final class SharingPickerPresenter: NSObject {
    weak var anchor: NSView?
    private(set) var picker: NSSharingServicePicker?
    private var subject: String?

    override nonisolated init() {
        super.init()
    }

    func targetView() -> NSView? {
        anchor?.window == nil ? NSApplication.shared.keyWindow?.contentView : anchor
    }

    func makePicker(_ items: [Any], subject: String?) -> NSSharingServicePicker? {
        self.subject = subject
        // Darling's initializer is unannotated and may return nil.
        let maybePicker: NSSharingServicePicker? = NSSharingServicePicker(items: items)
        guard let picker = maybePicker else {
            return nil
        }
        self.picker = picker
        // Darling's NSSharingService has no subject to set.
        #if !OPENSWIFTUI_DARLING
        picker.delegate = self
        #endif
        return picker
    }

    func present(_ items: [Any], subject: String?) {
        // A link collected into a menu has no view of its own.
        guard let view = targetView(), let picker = makePicker(items, subject: subject) else {
            return
        }
        #if OPENSWIFTUI_DARLING
        let below = NSRectEdge.rectEdgeMinY
        #else
        let below = NSRectEdge.minY
        #endif
        picker.show(relativeTo: view.bounds, of: view, preferredEdge: below)
    }
}

#if !OPENSWIFTUI_DARLING
extension SharingPickerPresenter: @preconcurrency NSSharingServicePickerDelegate {
    func sharingServicePicker(_ picker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if let subject {
            service?.subject = subject
        }
    }
}
#endif

struct SharingPickerAnchor: NSViewRepresentable, NonDrawingPlatformView {
    let presenter: SharingPickerPresenter

    func makeNSView(context: Context) -> SharingPickerAnchorView {
        SharingPickerAnchorView()
    }

    func updateNSView(_ view: SharingPickerAnchorView, context: Context) {
        presenter.anchor = view
    }
}

final class SharingPickerAnchorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
#endif
