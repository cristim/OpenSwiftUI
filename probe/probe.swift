// Public API only. Prints "equal" or "not equal" to our guesses, lengths and sizes, never a text.
import AppKit
import SwiftUI

@MainActor
func elements(_ e: Any, _ depth: Int = 0) -> [NSAccessibilityProtocol] {
    guard depth < 12, let a = e as? NSAccessibilityProtocol else { return [] }
    return [a] + (a.accessibilityChildren() ?? []).flatMap { elements($0, depth + 1) }
}

@main
struct Probe {
    @MainActor
    static func main() {
        NSApplication.shared.setActivationPolicy(.regular)
        let url = URL(string: "https://example.com/page")!
        func look(_ name: String, _ view: some View, guess: String) {
            let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 400, height: 100),
                                  styleMask: [.titled], backing: .buffered, defer: false)
            let host = NSHostingView(rootView: view.fixedSize())
            print(name, "fitting", host.fittingSize.width, host.fittingSize.height)
            window.contentView = host
            window.makeKeyAndOrderFront(nil)
            RunLoop.current.run(until: Date().addingTimeInterval(1))
            for e in elements(host) {
                let role = e.accessibilityRole()?.rawValue ?? "none"
                let texts = [e.accessibilityLabel(), e.accessibilityTitle(), e.accessibilityValue() as? String]
                let found = texts.compactMap { $0 }.filter { !$0.isEmpty }
                print(name, "element", role, found.map { "\($0 == guess ? "equal" : "not equal") length \($0.count)" })
            }
            window.orderOut(nil)
        }
        for (name, share, title) in [
            ("titled", AnyView(ShareLink("Probe title", item: url)), "Probe title"),
            ("plain", AnyView(ShareLink(item: url)), "Share…"),
        ] {
            look(name + " link", share, guess: title)
            look(name + " button+label", Button {} label: { Label(title, systemImage: "square.and.arrow.up") }, guess: title)
            look(name + " button", Button(title) {}, guess: title)
        }
        look("default label", DefaultShareLinkLabelProbe(url: url), guess: "Share…")
    }
}

struct DefaultShareLinkLabelProbe: View {
    let url: URL
    var body: some View { ShareLink(item: url).labelStyle(.titleOnly) }
}
