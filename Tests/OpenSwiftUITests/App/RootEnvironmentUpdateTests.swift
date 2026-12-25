//
//  RootEnvironmentUpdateTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
import OpenSwiftUICore
import Testing

@MainActor
struct RootEnvironmentUpdateTests {
    private final class Probe {
        var scenePhase: ScenePhase?
        var redactionReasons: RedactionReasons?
    }

    private struct Reader: View {
        @Environment(\.scenePhase) private var scenePhase
        @Environment(\.redactionReasons) private var redactionReasons
        let probe: Probe

        var body: some View {
            probe.scenePhase = scenePhase
            probe.redactionReasons = redactionReasons
            return Color.red
        }
    }

    private func root(_ probe: Probe, _ scenePhase: ScenePhase) -> some View {
        Reader(probe: probe).rootEnvironment(scenePhase: scenePhase)
    }

    private func settle(_ host: NSView) async throws {
        for _ in 0 ..< 5 {
            try await Task.sleep(nanoseconds: 20_000_000)
            host.needsLayout = true
            host.layoutSubtreeIfNeeded()
        }
    }

    // Only the modifier changes here, not the environment around it.
    @Test
    func aScenePhaseThatChangesAloneReachesTheView() async throws {
        let probe = Probe()
        let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: root(probe, .background))
        window.contentView = host
        try await settle(host)
        #expect(probe.scenePhase == .background)
        #expect(probe.redactionReasons == .privacy)

        host.rootView = root(probe, .active)
        try await settle(host)
        #expect(probe.scenePhase == .active)
        #expect(probe.redactionReasons == [])
    }
}
#endif
