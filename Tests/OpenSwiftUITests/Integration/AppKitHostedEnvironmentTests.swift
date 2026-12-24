// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
@_spi(ForOpenSwiftUIOnly)
@testable import OpenSwiftUICore
import Testing

private struct HostedLabelKey: EnvironmentKey {
    static let defaultValue = "none"
}

extension EnvironmentValues {
    fileprivate var hostedLabel: String {
        get { self[HostedLabelKey.self] }
        set { self[HostedLabelKey.self] = newValue }
    }
}

// A reference, so that the views holding it stay equal while the environment changes.
private final class Labels {
    var seen: [String] = []
}

private struct LabelReader: View {
    let labels: Labels

    @Environment(\.hostedLabel) private var label

    var body: some View {
        labels.seen.append(label)
        return Color.clear
    }
}

/// Hands its environment to a hosting view of its own and reads no key of it.
private struct EnvironmentForwarder: NSViewRepresentable {
    let labels: Labels
    let usesContext: Bool

    @Environment(\.self) private var environment

    init(labels: Labels, usesContext: Bool) {
        self.labels = labels
        self.usesContext = usesContext
    }

    func makeNSView(context: Context) -> NSHostingView<LabelReader> {
        NSHostingView(rootView: LabelReader(labels: labels))
    }

    func updateNSView(_ view: NSHostingView<LabelReader>, context: Context) {
        view.environmentOverride = usesContext ? context.environment : environment
    }
}

/// Stays equal across root updates, so the forwarder below it sees only the environment change.
private struct Forwarding: View {
    let labels: Labels
    let usesContext: Bool

    var body: some View {
        EnvironmentForwarder(labels: labels, usesContext: usesContext)
    }
}

@MainActor
private func checkForwardedChange(usesContext: Bool) {
    let labels = Labels()
    func content(_ label: String) -> some View {
        Forwarding(labels: labels, usesContext: usesContext)
            .environment(\.hostedLabel, label)
    }

    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let host = NSHostingView(rootView: content("a"))
    host.frame = frame
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    defer { window.close() }

    func settle(until label: String) {
        let end = Date().addingTimeInterval(3)
        while labels.seen.last != label && Date() < end {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }
    }

    settle(until: "a")
    #expect(labels.seen.last == "a")

    host.rootView = content("b")
    settle(until: "b")
    #expect(labels.seen.last == "b")
}

/// Stays equal across root updates, like `Forwarding`.
private struct PopoverAnchor: View {
    let labels: Labels

    var body: some View {
        Color.clear.popover(isPresented: .constant(true)) {
            LabelReader(labels: labels)
        }
    }
}

@MainActor
private func anchorViews(in view: NSView) -> [NSView] {
    (String(describing: type(of: view)) == "AnchorView" ? [view] : [])
        + view.subviews.flatMap { anchorViews(in: $0) }
}

// A popover waits for its anchor to have a size, so it holds the environment it was given.
@Test
@MainActor
func popoverWaitingForItsAnchorFollowsAnyKey() {
    let labels = Labels()
    func content(_ label: String) -> some View {
        PopoverAnchor(labels: labels)
            .environment(\.hostedLabel, label)
    }

    let frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    let host = NSHostingView(rootView: content("a"))
    host.frame = .zero
    let container = NSView(frame: frame)
    container.addSubview(host)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = container
    defer { window.close() }

    func settle(while condition: () -> Bool) {
        let end = Date().addingTimeInterval(3)
        repeat {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        } while condition() && Date() < end
    }

    settle { anchorViews(in: host).isEmpty }
    #expect(!anchorViews(in: host).isEmpty)

    host.rootView = content("b")
    settle { false }
    #expect(labels.seen.isEmpty)

    host.frame = frame
    settle { labels.seen.isEmpty }
    #expect(labels.seen.last == "b")
}

@Test
@MainActor
func environmentPropertyHandedToANestedHostFollowsAnyKey() {
    checkForwardedChange(usesContext: false)
}

@Test
@MainActor
func contextEnvironmentHandedToANestedHostFollowsAnyKey() {
    checkForwardedChange(usesContext: true)
}

@Test
@MainActor
func reassigningIdenticalHostedEnvironmentDoesNotInvalidate() {
    let host = NSHostingView(rootView: Color.clear)
    host.render(targetTimestamp: nil)
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    host.inheritedEnvironment = nil
    host.environmentOverride = nil
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    host.environmentOverride = EnvironmentValues()
    #expect(host.propertiesNeedingUpdate.contains(.environment))
    host.render(targetTimestamp: nil)
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    host.environmentOverride = EnvironmentValues()
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    host.environmentOverride = nil
    #expect(host.propertiesNeedingUpdate.contains(.environment))
    host.render(targetTimestamp: nil)
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    var env = EnvironmentValues()
    env.hostedLabel = "a"

    host.inheritedEnvironment = env
    host.environmentOverride = env
    host.render(targetTimestamp: nil)
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    host.inheritedEnvironment = env
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    host.environmentOverride = env
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    var changed = env
    changed.hostedLabel = "b"
    host.environmentOverride = changed
    #expect(host.propertiesNeedingUpdate.contains(.environment))

    host.render(targetTimestamp: nil)
    #expect(!host.propertiesNeedingUpdate.contains(.environment))

    let tracker = PropertyList.Tracker()
    let tracked = EnvironmentValues(changed.plist, tracker: tracker)
    #expect(!tracker.hasDifferentUsedValues(changed.plist))
    host.environmentOverride = tracked
    #expect(!host.propertiesNeedingUpdate.contains(.environment))
    #expect(tracker.hasDifferentUsedValues(changed.plist))

    host.inheritedEnvironment = changed
    #expect(host.propertiesNeedingUpdate.contains(.environment))
}
#endif
