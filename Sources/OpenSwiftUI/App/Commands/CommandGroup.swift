//
//  CommandGroup.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: Complete
//  ID: B3A3F592E699B55425F5A5625DAFF2C0 (SwiftUI)

import Foundation
import OpenAttributeGraphShims
public import OpenSwiftUICore

// MARK: - CommandGroup

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
/// Views for a group of a menu in the menu bar.
public struct CommandGroup<Content>: Commands where Content: View {
    var change: CommandOperation

    /// Adds the views to the end of the group.
    nonisolated public init(
        after group: CommandGroupPlacement,
        @ViewBuilder addition: () -> Content
    ) {
        change = CommandOperation(
            mutation: .append,
            placement: group,
            content: addition()
        )
    }

    /// Adds the views to the beginning of the group.
    nonisolated public init(
        before group: CommandGroupPlacement,
        @ViewBuilder addition: () -> Content
    ) {
        change = CommandOperation(
            mutation: .prepend,
            placement: group,
            content: addition()
        )
    }

    /// Fills a placement only once, so that commands listed on two scenes don't
    /// add their items twice.
    nonisolated init(
        initializing placement: CommandGroupPlacement,
        @ViewBuilder addition: () -> Content
    ) {
        change = CommandOperation(
            mutation: .initialize,
            placement: placement,
            content: addition()
        )
    }

    /// Replaces everything in the group with the views.
    nonisolated public init(
        replacing group: CommandGroupPlacement,
        @ViewBuilder addition: () -> Content
    ) {
        change = CommandOperation(
            mutation: .replace,
            placement: group,
            content: addition()
        )
    }

    public var body: some Commands {
        _openSwiftUIUnreachableCode()
    }

    public func _resolve(
        into resolved: inout _ResolvedCommands
    ) {
        if let resolver = change.resolver {
            resolver(change, &resolved)
        }
    }

    nonisolated public static func _makeCommands(
        content: _GraphValue<Self>,
        inputs: _CommandsInputs
    ) -> _CommandsOutputs {
        var outputs = PreferencesOutputs()
        outputs.makePreferenceWriter(
            inputs: inputs.preferences,
            key: CommandsList.Key.self,
            value: Attribute(MakeList(commandGroup: content.value))
        )
        return .init(preferences: outputs)
    }

    private struct MakeList: Rule {
        @Attribute var commandGroup: CommandGroup

        var value: CommandsList {
            CommandsList(
                items: [
                    .init(
                        value: .operation(commandGroup.change),
                        version: DisplayList.Version(forUpdate: ())
                    ),
                ]
            )
        }
    }
}

@available(*, unavailable)
extension CommandGroup: Sendable {}

// MARK: - CommandGroupPlacement

@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
/// A group of the menu bar. The menus and their groups are those of `AppKitCommandMenus`.
public struct CommandGroupPlacement {
    let name: Text
    let id: UUID

    init(_ text: String) {
        let name = Text(verbatim: text)
        name.assertUnstyled()
        self.init(name: name, id: UUID())
    }

    init(name: Text, id: UUID) {
        self.name = name
        self.id = id
    }

    public static let appInfo = CommandGroupPlacement("App Info")
    public static let appSettings = CommandGroupPlacement("App Settings")
    public static let systemServices = CommandGroupPlacement("System Services")
    public static let appVisibility = CommandGroupPlacement("App Visibility")
    public static let appTermination = CommandGroupPlacement("App Termination")
    public static let newItem = CommandGroupPlacement("New Item")
    public static let saveItem = CommandGroupPlacement("Save Item")
    public static let importExport = CommandGroupPlacement("Import/Export Item")
    public static let printItem = CommandGroupPlacement("Print Item")
    public static let undoRedo = CommandGroupPlacement("Undo/Redo")
    public static let pasteboard = CommandGroupPlacement("Pasteboard")
    public static let textEditing = CommandGroupPlacement("Text Editing")
    public static let textFormatting = CommandGroupPlacement("Text Formatting")
    public static let toolbar = CommandGroupPlacement("Toolbar")
    public static let sidebar = CommandGroupPlacement("Sidebar")
    public static let windowSize = CommandGroupPlacement("Window Size")
    @available(iOS, unavailable)
    public static let windowList = CommandGroupPlacement("Window List")
    public static let windowArrangement = CommandGroupPlacement("Window Arrangement")
    public static let help = CommandGroupPlacement("Help")

    @available(iOS, unavailable)
    static let appShortcuts = CommandGroupPlacement("App Shortcuts")

    @available(OpenSwiftUI_v4_0, *)
    @available(iOS, unavailable)
    public static let singleWindowList: CommandGroupPlacement = CommandGroupPlacement("Singleton Window List")
}

// MARK: - CommandGroupPlacementBox

struct CommandGroupPlacementBox: Hashable {
    var placement: CommandGroupPlacement

    func hash(into hasher: inout Hasher) {
        hasher.combine(placement.id)
    }

    static func == (lhs: CommandGroupPlacementBox, rhs: CommandGroupPlacementBox) -> Bool {
        lhs.placement.id == rhs.placement.id
    }
}
