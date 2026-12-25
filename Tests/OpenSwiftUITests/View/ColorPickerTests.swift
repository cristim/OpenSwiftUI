//
//  ColorPickerTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import Foundation
import OpenSwiftUI
import Testing

@MainActor
private func colorWells(in view: NSView) -> [NSColorWell] {
    ((view as? NSColorWell).map { [$0] } ?? []) + view.subviews.flatMap { colorWells(in: $0) }
}

@MainActor
private func settle(_ host: NSView) async throws {
    for _ in 0 ..< 5 {
        try await Task.sleep(nanoseconds: 20_000_000)
        host.needsLayout = true
        host.layoutSubtreeIfNeeded()
    }
}

@MainActor
private final class Record {
    var color = Color(red: 1, green: 0, blue: 0)
    var writes = 0

    func picker(supportsOpacity: Bool = true) -> ColorPicker<Text> {
        ColorPicker(
            "Tint",
            selection: Binding(get: { self.color }, set: { self.color = $0; self.writes += 1 }),
            supportsOpacity: supportsOpacity
        )
    }
}

@MainActor
private func components(_ color: NSColor) throws -> [CGFloat] {
    let color = try #require(color.usingColorSpace(.sRGB))
    return [color.redComponent, color.greenComponent, color.blueComponent, color.alphaComponent]
        .map { ($0 * 100).rounded() / 100 }
}

/// What the panel does to an active well: give it a color and send its action.
@MainActor
private func pick(_ color: NSColor, in well: NSColorWell) {
    well.color = color
    well.sendAction(well.action, to: well.target)
}

@MainActor
private func withWell(
    _ record: Record,
    supportsOpacity: Bool = true,
    check: (NSHostingView<AnyView>, NSColorWell) async throws -> Void
) async throws {
    let frame = CGRect(x: 0, y: 0, width: 300, height: 100)
    let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: AnyView(record.picker(supportsOpacity: supportsOpacity)))
    host.frame = frame
    window.contentView = host
    defer {
        NSColorPanel.shared.close()
        window.close()
    }
    try await settle(host)
    let well = try #require(colorWells(in: host).first)
    try await check(host, well)
}

@MainActor
@Suite(.serialized)
struct ColorPickerTests {
    // Mutations: write the binding in updateNSView; drop the unchanged color check.
    @Test
    func showsTheBindingAndWritesOnlyAChangedColor() async throws {
        let record = Record()
        try await withWell(record) { host, well in
            let initialComponents = try components(well.color)
            #expect(initialComponents == [1, 0, 0, 1])
            well.sendAction(well.action, to: well.target)
            try await settle(host)
            #expect(record.writes == 0)

            pick(NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1), in: well)
            #expect(record.writes == 1)
            let updatedComponents = try components(NSColor(record.color))
            #expect(updatedComponents == [0, 0, 1, 1])
        }
    }

    // Mutation: keep the picked alpha without supportsOpacity, or always drop it.
    @Test(arguments: [(false, CGFloat(1)), (true, CGFloat(0.5))])
    func opacityIsWrittenOnlyWhenSupported(supportsOpacity: Bool, expected: CGFloat) async throws {
        let record = Record()
        try await withWell(record, supportsOpacity: supportsOpacity) { _, well in
            #expect(well.supportsAlpha == supportsOpacity)
            pick(NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 0.5), in: well)
            let alpha = try components(NSColor(record.color))[3]
            #expect(alpha == expected)
        }
    }

    // Mutation: no `deactivate` when the bound value changes from outside.
    @Test
    func anOutsideChangeDeactivatesTheWell() async throws {
        let record = Record()
        try await withWell(record) { host, well in
            well.activate(true)
            try #require(well.isActive)

            record.color = Color(red: 0, green: 1, blue: 0)
            host.rootView = AnyView(record.picker())
            try await settle(host)
            #expect(!well.isActive)
            let wellComponents = try components(well.color)
            #expect(wellComponents == [0, 1, 0, 1])

            NSColorPanel.shared.color = NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
            try await settle(host)
            #expect(record.writes == 0)
        }
    }

    // Mutations: no `deactivate` when disabled; no `isEnabled` check in the action.
    @Test
    func aDisabledWellIsInactiveAndDoesNotWrite() async throws {
        let record = Record()
        try await withWell(record) { host, well in
            well.activate(true)
            try #require(well.isActive)

            host.rootView = AnyView(record.picker().disabled(true))
            try await settle(host)
            #expect(!well.isActive)

            pick(NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1), in: well)
            #expect(record.writes == 0)
            let wellComponents = try components(well.color)
            #expect(wellComponents == [1, 0, 0, 1])
        }
    }

    // Mutation: no `deactivate` or no cleared target on dismantle.
    @Test
    func aRemovedWellNoLongerWrites() async throws {
        let record = Record()
        try await withWell(record) { host, well in
            well.activate(true)
            try #require(well.isActive)

            host.rootView = AnyView(EmptyView())
            try await settle(host)
            #expect(!well.isActive)
            #expect(well.target == nil)

            NSColorPanel.shared.color = NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
            try await settle(host)
            #expect(record.writes == 0)
        }
    }
}
#endif
