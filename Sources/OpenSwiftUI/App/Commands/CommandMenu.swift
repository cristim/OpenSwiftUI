//
//  CommandMenu.swift
//  OpenSwiftUI
//
//  Status: WIP

import Foundation
import OpenAttributeGraphShims
public import OpenSwiftUICore

// MARK: - CommandMenu

/// A top-level menu of the menu bar, with the buttons and dividers in its
/// content.
@available(OpenSwiftUI_v2_0, *)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
public struct CommandMenu<Content>: Commands where Content: View {
    var name: Text
    var content: Content

    /// Creates a menu with a localized title.
    public init(_ nameKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(Text(nameKey), content: content)
    }

    /// Creates a menu with a title.
    public init(_ name: Text, @ViewBuilder content: () -> Content) {
        self.name = name
        self.content = content()
    }

    /// Creates a menu with a title from a string.
    @_disfavoredOverload
    public init<S>(_ name: S, @ViewBuilder content: () -> Content) where S: StringProtocol {
        self.init(Text(name), content: content)
    }

    @available(OpenSwiftUI_v3_0, *)
    nonisolated public static func _makeCommands(
        content: _GraphValue<Self>,
        inputs: _CommandsInputs
    ) -> _CommandsOutputs {
        var outputs = PreferencesOutputs()
        // The id belongs to the graph node: the menu keeps it, and so its state,
        // when the app's body is evaluated again.
        outputs.makePreferenceWriter(
            inputs: inputs.preferences,
            key: CommandsList.Key.self,
            value: Attribute(MakeList(menu: content.value, id: UUID()))
        )
        return .init(preferences: outputs)
    }

    public var body: some Commands {
        _openSwiftUIUnreachableCode()
    }

    public func _resolve(into resolved: inout _ResolvedCommands) {
        let change = operation(id: UUID())
        change.resolver?(change, &resolved)
    }

    private func operation(id: UUID) -> CommandOperation {
        CommandOperation(
            mutation: .topLevel,
            placement: CommandGroupPlacement(name: name, id: id),
            content: content
        )
    }

    private struct MakeList: Rule {
        @Attribute var menu: CommandMenu
        let id: UUID

        var value: CommandsList {
            CommandsList(
                items: [
                    .init(
                        value: .operation(menu.operation(id: id)),
                        version: DisplayList.Version(forUpdate: ())
                    ),
                ]
            )
        }
    }
}

@available(*, unavailable)
extension CommandMenu: Sendable {}
