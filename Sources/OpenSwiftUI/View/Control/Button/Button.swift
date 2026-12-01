//
//  ButtonRole.swift
//  OpenSwiftUI
//
//  Audited for 3.5.2
//  Status: Empty

public struct Button<Label>: View where Label: View {
    private let action: () -> Void
    private let label: Label

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    // Darling fork: a tap on the label runs the action. The real Button resolves its ButtonStyle; that is not ported yet.
    public var body: some View { label.onTapGesture(perform: action) }
}
