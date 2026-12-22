// FB1: how Apple's SwiftUI opens and reuses windows through openWindow. Public API only; calls and prints.
// Usage: fb1 <scenario>. Built with -D APPKIT_ONLY it is a plain AppKit app with no SwiftUI App.
import AppKit
import SwiftUI

func say(_ line: String) {
    print("FB1 " + line)
    fflush(stdout)
}

let scenario = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""

func startWatchdog() {
    DispatchQueue.global().asyncAfter(deadline: .now() + 60) {
        say("FAIL: watchdog")
        _exit(3)
    }
}

/// Carries a content view's description into the AppKit view tree, so it can be read per window.
final class TagView: NSView {
    var info = ""
}

struct Tag: NSViewRepresentable {
    let info: String

    func makeNSView(context: Context) -> TagView {
        let view = TagView()
        view.info = info
        return view
    }

    func updateNSView(_ view: TagView, context: Context) {
        view.info = info
    }
}

struct Step {
    let name: String
    let action: @MainActor () -> Void
}

@MainActor
enum Harness {
    static var openWindow: OpenWindowAction?
    static var hostedOpenWindow: OpenWindowAction?
    static var setters: [Int: (Int) -> Void] = [:]
    static var handMade: NSWindow?
    static var lastInstance = 0
    static var started = false

    static func nextInstance() -> Int {
        lastInstance += 1
        return lastInstance
    }

    static func tags(in view: NSView) -> [String] {
        let own = (view as? TagView).map { [$0.info] } ?? []
        return own + view.subviews.flatMap { tags(in: $0) }
    }

    static func describe(_ window: NSWindow) -> String {
        let content = window.contentView.map { tags(in: $0) } ?? []
        return "#\(window.windowNumber) \"\(window.title)\" key=\(window.isKeyWindow) \(content)"
    }

    static func report(_ label: String) {
        let visible = NSApp.windows.filter { $0.isVisible }
        say("\(label): visible=\(visible.count) all=\(NSApp.windows.count) active=\(NSApp.isActive)")
        say("\(label): front=\(NSApp.orderedWindows.first.map { describe($0) } ?? "none")")
        for window in visible.sorted(by: { $0.windowNumber < $1.windowNumber }) {
            say("\(label):   window \(describe(window))")
        }
    }

    static func open(_ id: String) {
        guard let openWindow else { return say("FAIL: no openWindow action") }
        openWindow(id: id)
    }

    static func open<D: Codable & Hashable>(_ id: String, value: D) {
        guard let openWindow else { return say("FAIL: no openWindow action") }
        openWindow(id: id, value: value)
    }

    static func window(tagged text: String) -> NSWindow? {
        NSApp.windows.first { window in
            window.isVisible && (window.contentView.map { tags(in: $0) } ?? []).contains { $0.contains(text) }
        }
    }

    static func setBinding(from old: Int, to new: Int) {
        guard let window = window(tagged: "value=Optional(\(old))"),
              let info = window.contentView.flatMap({ tags(in: $0).first }),
              let instance = info.split(separator: " ").compactMap({ part in
                  part.hasPrefix("instance=") ? Int(part.dropFirst("instance=".count)) : nil
              }).first,
              let setter = setters[instance]
        else { return say("FAIL: no window presents \(old)") }
        setter(new)
    }

    static func close(presenting value: Int) {
        guard let window = window(tagged: "value=Optional(\(value))") else {
            return say("FAIL: no window presents \(value)")
        }
        say("closing \(describe(window))")
        window.close()
    }

    /// Runs the steps one second apart; reports right after each call and again after the run loop has turned.
    static func run(_ steps: [Step], from index: Int = 0) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            MainActor.assumeIsolated {
                if index > 0 { report("after \(steps[index - 1].name)") }
                guard index < steps.count else {
                    say("DONE: \(scenario)")
                    exit(0)
                }
                say("step \(steps[index].name)")
                steps[index].action()
                report("sync \(steps[index].name)")
                run(steps, from: index + 1)
            }
        }
    }

    static func steps() -> [Step] {
        func openStep(_ id: String) -> Step {
            Step(name: "openWindow(id: \(id))") { open(id) }
        }
        func valueStep<D: Codable & Hashable>(_ id: String, _ value: D) -> Step {
            Step(name: "openWindow(id: \(id), value: \(String(reflecting: value)))") { open(id, value: value) }
        }
        switch scenario {
        case "unknown-id":
            return [openStep("nope")]
        case "wrong-value-type":
            return [valueStep("doc", "text")]
        case "value-for-plain-group":
            return [valueStep("tool", 1)]
        case "values":
            return [
                valueStep("doc", 1),
                Step(name: "set binding 1 to 2") { setBinding(from: 1, to: 2) },
                valueStep("doc", 2),
                valueStep("doc", 1),
                Step(name: "close window presenting 1") { close(presenting: 1) },
                valueStep("doc", 1),
            ]
        case "nil-value-twice":
            return [openStep("doc"), openStep("doc")]
        case "plain-twice":
            return [openStep("tool"), openStep("tool")]
        case "solo-twice":
            // Another window in between shows whether the second call fronts the first Solo window.
            return [openStep("solo"), openStep("tool"), openStep("solo")]
        case "hosted":
            return [
                Step(name: "make hand-made NSHostingView window") { makeHandMadeWindow() },
                Step(name: "openWindow(id: tool) from the hosted view") {
                    guard let action = hostedOpenWindow else { return say("FAIL: hosted view never appeared") }
                    action(id: "tool")
                },
            ]
        default:
            say("FAIL: unknown scenario \(scenario)")
            exit(2)
        }
    }

    static func makeHandMadeWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 300, height: 200),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "HandMade"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: HostedView())
        window.makeKeyAndOrderFront(nil)
        handMade = window
    }
}

struct HostedView: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("hosted")
            .frame(width: 200, height: 100)
            .onAppear {
                Harness.hostedOpenWindow = openWindow
                say("hosted view appeared")
                #if APPKIT_ONLY
                Harness.run([
                    Step(name: "openWindow(id: tool) without a SwiftUI App") { openWindow(id: "tool") },
                ])
                #endif
            }
    }
}

#if APPKIT_ONLY

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        Harness.report("launch")
        Harness.makeHandMadeWindow()
    }
}

@main
enum FB1AppKit {
    @MainActor
    static func main() {
        startWatchdog()
        say("start \(scenario) \(ProcessInfo.processInfo.operatingSystemVersionString)")
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

#else

struct LaunchView: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ContentView(scene: "launch", value: nil)
            .onAppear {
                guard !Harness.started else { return }
                Harness.started = true
                Harness.openWindow = openWindow
                NSApp.activate(ignoringOtherApps: true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    MainActor.assumeIsolated {
                        Harness.report("launch")
                        Harness.run(Harness.steps())
                    }
                }
            }
    }
}

struct ContentView: View {
    let scene: String
    let value: Binding<Int?>?
    @State private var instance = 0

    var body: some View {
        let shown = value.map { String(describing: $0.wrappedValue) } ?? "none"
        let info = "scene=\(scene) instance=\(instance) value=\(shown)"
        Text(info)
            .frame(width: 320, height: 120)
            .background(Tag(info: info))
            .onAppear {
                if instance == 0 {
                    let new = Harness.nextInstance()
                    instance = new
                    if let value { Harness.setters[new] = { value.wrappedValue = $0 } }
                    say("appear scene=\(scene) new instance=\(new) value=\(shown)")
                } else {
                    say("appear \(info)")
                }
            }
            .onDisappear { say("disappear \(info)") }
    }
}

@main
struct FB1App: App {
    init() {
        startWatchdog()
        say("start \(scenario) \(ProcessInfo.processInfo.operatingSystemVersionString)")
    }

    var body: some Scene {
        WindowGroup("Launch") { LaunchView() }
        WindowGroup("Tool", id: "tool") { ContentView(scene: "tool", value: nil) }
        WindowGroup("Doc", id: "doc", for: Int.self) { ContentView(scene: "doc", value: $0) }
        Window("Solo", id: "solo") { ContentView(scene: "solo", value: nil) }
    }
}

#endif
