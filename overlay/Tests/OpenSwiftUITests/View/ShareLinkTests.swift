//
//  ShareLinkTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import CoreTransferable
import OpenAttributeGraphShims
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct ShareLinkTests {
    private struct Note: Transferable {
        var text: String

        static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(exportedContentType: .utf8PlainText) { Data($0.text.utf8) }
        }
    }

    private let url = URL(string: "https://example.com/page")!

    @Test
    func initializersKeepTheirArguments() {
        let titled = ShareLink("Title", item: url, subject: Text("Subject"), message: Text("Message"))
        #expect(Array(titled.items) == [url])
        #expect(titled.subject == Text("Subject"))
        #expect(titled.message == Text("Message"))
        #expect(titled.label.title == Text("Title"))

        let plain = ShareLink(item: url)
        #expect(plain.subject == nil)
        #expect(plain.label.title == nil)

        let several = ShareLink(items: [url, url])
        #expect(several.items.count == 2)

        let custom = ShareLink(item: url) { Text("Custom") }
        #expect(custom.label == Text("Custom"))

        let dynamicTitle: String = "Dynamic"
        let fromString = ShareLink(dynamicTitle, item: url)
        #expect(fromString.label.title == Text(verbatim: "Dynamic"))
    }

    @Test
    func itemsForThePicker() throws {
        #expect(sharingItems([URL]()).isEmpty)
        #expect(try #require(sharingItems([url]).first as? NSURL) == url as NSURL)
        #expect(try #require(sharingItems(["words"]).first as? NSString) == "words")
        let provider = try #require(sharingItems([Note(text: "note")]).first as? NSItemProvider)
        #expect(provider.registeredTypeIdentifiers == ["public.utf8-plain-text"])
    }

    @Test(.disabled(if: attributeGraphVendor == .oag))
    func hostedLinkHasAnAnchorForThePicker() throws {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        let host = NSHostingView(rootView: ShareLink("Title", item: url))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        #expect(firstSubview(of: SharingPickerAnchorView.self, in: host) != nil)
    }

    @Test
    func presentingMakesAPickerForTheAnchor() throws {
        let presenter = SharingPickerPresenter()
        let detached = SharingPickerAnchorView(frame: NSRect(x: 10, y: 10, width: 80, height: 20))
        #expect(detached.hitTest(.zero) == nil)
        presenter.anchor = detached
        #expect(presenter.targetView() === NSApplication.shared.keyWindow?.contentView)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.contentView?.addSubview(detached)
        #expect(presenter.targetView() === detached)

        // Do not call show(relativeTo:of:preferredEdge:) here: on headless macOS
        // ShareKit blocks synchronously waiting on SFShareSheetService XPC.
        let picker = try #require(presenter.makePicker(sharingItems([url]), subject: "Subject"))
        #expect(presenter.picker === picker)
        #if !OPENSWIFTUI_DARLING
        #expect(picker.delegate === presenter)
        let service = NSSharingService(title: "Test", image: NSImage(), alternateImage: nil) {}
        presenter.sharingServicePicker(picker, didChoose: service)
        #expect(service.subject == "Subject")
        #endif
    }

    private func firstSubview<V: NSView>(of type: V.Type, in view: NSView) -> V? {
        (view as? V) ?? view.subviews.lazy.compactMap { firstSubview(of: type, in: $0) }.first
    }
}
#endif
