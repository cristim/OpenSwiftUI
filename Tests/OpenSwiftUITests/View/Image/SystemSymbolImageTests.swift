// Copyright (C) 2026 Lubos Dolezel

#if os(macOS) && !OPENSWIFTUI_LINK_COREUI
import AppKit
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
@testable import OpenSwiftUI
import Testing

@Suite("SystemSymbolImage AppKit Fallback Tests")
struct SystemSymbolImageTests {
    @MainActor
    private func platformEnvironment() -> EnvironmentValues {
        var environment = EnvironmentValues()
        environment.configureForPlatform(traitCollection: nil)
        return environment
    }

    @Test
    @MainActor
    @available(macOS 11.0, *)
    func systemSymbolResolvesViaAppKitFallback() {
        let context = ImageResolutionContext(environment: platformEnvironment())
        let image = Image(systemName: "info.circle")
        let resolved = image.provider.resolve(in: context)
        #expect(resolved.image.contents != nil)
        #expect(resolved.size.width > 0)
        #expect(resolved.size.height > 0)
        #expect(resolved.image.isTemplate)
    }

    @Test
    @MainActor
    @available(macOS 11.0, *)
    func emptySystemSymbolFallsThroughToError() {
        let context = ImageResolutionContext(environment: platformEnvironment())
        let image = Image(systemName: "")
        let resolved = image.provider.resolve(in: context)
        #expect(resolved.image.contents == nil)
        #expect(resolved.size == .zero)
    }

    @Test
    @MainActor
    @available(macOS 11.0, *)
    func systemSymbolSizesInsideHostingController() {
        _ = NSApplication.shared
        let controller = NSHostingController(rootView: Image(systemName: "square.grid.2x2"))
        let size = controller.sizeThatFits(in: CGSize(width: 200, height: 200))
        #expect(size.width > 0)
        #expect(size.height > 0)
    }
}
#endif
