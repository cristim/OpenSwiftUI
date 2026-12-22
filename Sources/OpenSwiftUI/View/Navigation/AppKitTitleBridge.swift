// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit

/// One window string overridden by a preference, and the value to put back afterwards.
struct WindowStringOverride {
    private var saved: (previous: String, applied: String)?

    /// The string the window should now get, or nil to leave it alone.
    mutating func update(to value: String?, current: String) -> String? {
        guard let value else {
            // On removal, a later writer keeps its value.
            defer { saved = nil }
            return current == saved?.applied ? saved?.previous : nil
        }
        guard value != saved?.applied || value != current else { return nil }
        let previous = saved.map { current == $0.applied ? $0.previous : current } ?? current
        saved = (previous, value)
        return value
    }
}

/// Shows the navigation title and subtitle of a hosting view in its window.
@MainActor
final class AppKitTitleBridge {
    private weak var window: NSWindow?
    private var title = WindowStringOverride()
    private var subtitle = WindowStringOverride()
    private var hidTitle = false

    func update(title newTitle: String?, subtitle newSubtitle: String?, hidesTitle: Bool, in window: NSWindow) {
        if self.window !== window {
            detach()
            self.window = window
        }
        if let value = title.update(to: newTitle, current: window.title) {
            window.title = value
        }
        if #available(macOS 11.0, *), let value = subtitle.update(to: newSubtitle, current: window.subtitle) {
            window.subtitle = value
        }
        // A title that the scene already hides stays hidden.
        if hidesTitle, window.titleVisibility != .hidden {
            window.titleVisibility = .hidden
            hidTitle = true
        } else if !hidesTitle, hidTitle {
            window.titleVisibility = .visible
            hidTitle = false
        }
    }

    func detach() {
        if let window {
            update(title: nil, subtitle: nil, hidesTitle: false, in: window)
        }
        window = nil
    }
}
#endif
