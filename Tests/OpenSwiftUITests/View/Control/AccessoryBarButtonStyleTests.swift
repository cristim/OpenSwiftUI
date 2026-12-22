//
//  AccessoryBarButtonStyleTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import Testing

private struct ProminenceReader: View {
    @Environment(\.borderedButtonProminence) private var prominence
    let report: (Bool?) -> Void

    var body: some View {
        report(prominence)
        return Color.clear
    }
}

@MainActor
struct AccessoryBarButtonStyleTests {
    @Test
    func buttonsUnderTheStyleGetThePlainPlatter() {
        var seen: [Bool?] = []
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let host = NSHostingView(rootView: ProminenceReader { seen.append($0) }.buttonStyle(.accessoryBar))
        host.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }

        host.layoutSubtreeIfNeeded()
        #expect(seen.last == .some(false))
    }
}
#endif
