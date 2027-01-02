// Copyright (C) 2026 Lubos Dolezel

import Foundation
public import OpenSwiftUICore
#if os(macOS)
import AppKit
#endif

@available(OpenSwiftUI_v3_0, *)
public struct BorderedButtonStyle: PrimitiveButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        BorderedButtonSurface(label: configuration.label, role: configuration.role, action: configuration.trigger, prominent: false)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension PrimitiveButtonStyle where Self == BorderedButtonStyle {
    public static var bordered: Self { .init() }
}

// Unary so a List row expands the button inside its row environment instead of before it.
@available(OpenSwiftUI_v3_0, *)
struct BorderedButtonSurface<Label: View>: View, UnaryView {
    let label: Label
    let role: ButtonRole?
    let action: () -> Void
    let prominent: Bool

    @Environment(\._buttonBorderShape) private var borderShape
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.groupedButtonMetrics) private var groupMetrics
    @Environment(\.tintColor) private var tint

    var body: some View {
        #if os(macOS)
        if groupMetrics != nil {
            surface.overlay { GroupedButtonAction(action: action) }
        } else {
            tappableSurface
        }
        #else
        tappableSurface
        #endif
    }

    private var tappableSurface: some View {
        surface.onTapGesture {
            if isEnabled { action() }
        }
    }

    private var surface: some View {
        let platter = Platter(borderShape: borderShape)
        // GUESS: a destructive button stays red whatever the tint is.
        let accent = role == .destructive ? Color.red : tint ?? Color.accentColor
        return styledLabel
            .padding(.horizontal, groupMetrics?.horizontalInset ?? 8)
            .padding(.vertical, groupMetrics == nil ? 4 : 0)
            .frame(height: groupMetrics?.height)
            .background(platter.fill(prominent ? accent : Color.primary.opacity(0.12)))
            .opacity(isEnabled ? 1 : 0.5)
    }

    // One chain with conditional values: a toggle changes `prominent`, and the label must keep its state.
    @ViewBuilder
    private var styledLabel: some View {
        let isProminent = prominent
        let isDestructive = role == .destructive
        if #available(OpenSwiftUI_v5_0, *) {
            label
                .transformEnvironment(\.backgroundProminence) { @Sendable prominence in
                    prominence = isProminent ? .increased : .standard
                }
                .transformEnvironment(\.foregroundStyle) { @Sendable style in
                    if !isProminent && isDestructive { style = AnyShapeStyle(Color.red) }
                }
                .transformEnvironment(\.listSymbolColor) { @Sendable symbolColor in
                    if symbolColor?.overridesForeground == false { symbolColor = nil }
                }
        } else {
            label
                .transformEnvironment(\.foregroundStyle) { @Sendable style in
                    if isProminent {
                        style = AnyShapeStyle(Color.white)
                    } else if isDestructive {
                        style = AnyShapeStyle(Color.red)
                    }
                }
                .transformEnvironment(\.listSymbolColor) { @Sendable symbolColor in
                    if symbolColor?.overridesForeground == false || (isProminent && symbolColor?.color == .primary) {
                        symbolColor = nil
                    }
                }
        }
    }

    private struct Platter: Shape {
        let borderShape: ButtonBorderShape

        nonisolated func path(in rect: CGRect) -> Path {
            borderShape.platterPath(in: rect, defaultRadius: 6)
        }
    }
}

#if os(macOS)
private struct GroupedButtonAction: NSViewRepresentable, NonDrawingPlatformView {
    var action: () -> Void

    func makeNSView(context: Context) -> NSButton {
        let button = ActionButton(frame: .zero)
        button.setButtonType(.momentaryPushIn)
        button.title = ""
        // SwiftUI continues to draw the label and bezel. AppKit handles pointer and keyboard activation.
        button.isTransparent = true
        button.target = context.coordinator
        button.action = #selector(Coordinator.activate(_:))
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        button.isEnabled = context.environment.isEnabled
        context.coordinator.action = action
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSButton, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    static func dismantleNSView(_ button: NSButton, coordinator: Coordinator) {
        button.isEnabled = false
        button.target = nil
        coordinator.action = nil
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }

    private final class ActionButton: NSButton {
        override func sendAction(_ action: Selector?, to target: Any?) -> Bool {
            // A dismantled overlay must not route its action into the responder chain.
            guard isEnabled, let target else { return false }
            return super.sendAction(action, to: target)
        }
    }

    final class Coordinator: PlatformViewCoordinator {
        var action: (() -> Void)?

        init(action: @escaping () -> Void) {
            self.action = action
        }

        @objc func activate(_ button: NSButton) {
            guard button.isEnabled else { return }
            weakDispatchUpdate { [weak self] in
                self?.action?()
            }
        }
    }
}
#endif
