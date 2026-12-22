//
//  SceneStorageStore.swift
//  OpenSwiftUI

#if os(macOS)
import Dispatch
import Foundation

/// Keeps the scene storage of the stored windows in user defaults.
// AppKit's window state restoration isn't used: darling-cocotron encodes windows only at quit and only with
// NSQuitAlwaysKeepsWindows set; otherwise it deletes the saved state.
@preconcurrency
@MainActor
final class SceneStorageStore {
    private let defaults: UserDefaults
    private var scenes: [String: SceneStorageValues] = [:]
    private var isSaveScheduled = false
    private var isTerminating = false

    init(defaults: UserDefaults) {
        self.defaults = defaults
        // The store lives as long as the app, so the observer is never removed.
        _ = NotificationCenter.default.addObserver(
            forName: .init("NSApplicationWillTerminateNotification"),
            object: nil,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.terminate()
            }
        }
    }

    /// The defaults key of a scene, the same in every launch.
    static func key(for id: SceneID, in items: [SceneList.Item]) -> String? {
        switch id {
        case let .string(string):
            "SceneStorage.id.\(string)"
        case .type:
            // Not the type's name, which holds an address for a private type.
            items.firstIndex { $0.id == id }.map { "SceneStorage.position.\($0)" }
        }
    }

    /// The values of a new window. Without a key they are kept in memory only.
    func values(forKey key: String?) -> SceneStorageValues {
        guard let key else {
            return SceneStorageValues()
        }
        let values = SceneStorageValues(defaults.dictionary(forKey: key) ?? [:])
        values.didChange = { [weak self] in
            MainActor.assumeIsolated {
                self?.scheduleSave()
            }
        }
        scenes[key] = values
        return values
    }

    /// Forgets a scene whose window was closed. Quitting keeps it.
    func close(key: String) {
        guard !isTerminating else {
            return
        }
        scenes[key] = nil
        defaults.removeObject(forKey: key)
    }

    func terminate() {
        isTerminating = true
        save()
    }

    private func scheduleSave() {
        guard !isSaveScheduled else {
            return
        }
        isSaveScheduled = true
        // At most two saves a second: synchronize() blocks the main thread.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            MainActor.assumeIsolated {
                self.isSaveScheduled = false
                self.save()
            }
        }
    }

    private func save() {
        for (key, values) in scenes {
            let saved = values.restoredValue()
            if saved.isEmpty {
                // An app without SceneStorage gets no entry, and no older one stays behind.
                defaults.removeObject(forKey: key)
            } else {
                defaults.set(saved, forKey: key)
            }
        }
        // A crash, a kill or the exit after quitting must not lose the values.
        defaults.synchronize()
    }
}
#endif
