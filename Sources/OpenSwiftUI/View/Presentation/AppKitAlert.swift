// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
@_spi(ForOpenSwiftUIOnly)
@_spi(Private)
public import OpenSwiftUICore
public import Foundation
import AppKit
import Dispatch

@available(OpenSwiftUI_v1_0, *)
extension View {
    public nonisolated func alert(
        isPresented: Binding<Bool>,
        content: () -> Alert
    ) -> some View {
        let alert = isPresented.wrappedValue ? content() : nil
        return background {
            AlertHost<EmptyView>(
                isPresented: isPresented,
                title: alert?.title,
                message: alert?.message,
                buttons: alert?.buttons ?? [],
                actions: nil
            )
        }
    }

    /// Presents an alert using the given identifiable item as a data source for its content.
    public nonisolated func alert<Item: Identifiable>(
        item: Binding<Item?>,
        content: (Item) -> Alert
    ) -> some View {
        let current = item.wrappedValue
        let alert = current.map(content)
        let presented = Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )
        return background {
            AlertHost<EmptyView>(
                isPresented: presented,
                itemID: current.map { AnyHashable($0.id) },
                title: alert?.title,
                message: alert?.message,
                buttons: alert?.buttons ?? [],
                actions: nil
            )
        }
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    public nonisolated func alert<E: LocalizedError, A: View>(
        isPresented: Binding<Bool>,
        error: E?,
        @ViewBuilder actions: () -> A
    ) -> some View {
        let error = isPresented.wrappedValue ? error : nil
        return background {
            AlertHost(
                isPresented: isPresented,
                title: error.map { Text(verbatim: $0.localizedDescription) },
                message: error?.recoverySuggestion.map { Text(verbatim: $0) },
                buttons: [],
                actions: error.map { _ in actions() }
            )
        }
    }

    /// Presents an alert for a localized error, with actions and a message
    /// that are built from that error.
    ///
    /// The alert's title is the error's localized description.
    ///
    /// - Parameters:
    ///   - isPresented: A binding that controls whether the alert is shown.
    ///   - error: The error to present. The alert is not shown while this is `nil`.
    ///   - actions: A view builder for the alert's buttons, given the error.
    ///   - message: A view builder for the alert's message, given the error.
    public nonisolated func alert<E: LocalizedError, A: View, M: View>(
        isPresented: Binding<Bool>,
        error: E?,
        @ViewBuilder actions: (E) -> A,
        @ViewBuilder message: (E) -> M
    ) -> some View {
        let error = isPresented.wrappedValue ? error : nil
        return background {
            AlertHost(
                isPresented: isPresented,
                title: error.map { Text(verbatim: $0.localizedDescription) },
                message: error.flatMap { message($0) as? Text },
                buttons: [],
                actions: error.map { actions($0) }
            )
        }
    }

    private func alertHost<A: View, M: View>(
        title: Text,
        isPresented: Binding<Bool>,
        actions: () -> A,
        message: () -> M
    ) -> some View {
        let shown = isPresented.wrappedValue
        return background {
            AlertHost(
                isPresented: isPresented,
                title: shown ? title : nil,
                message: shown ? message() as? Text : nil,
                buttons: [],
                actions: shown ? actions() : nil
            )
        }
    }

    public nonisolated func alert<A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        alertHost(title: Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    @_disfavoredOverload
    public nonisolated func alert<S: StringProtocol, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        alertHost(title: Text(title), isPresented: isPresented, actions: actions, message: message)
    }

    public nonisolated func alert<A: View, M: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        alertHost(title: title, isPresented: isPresented, actions: actions, message: message)
    }

    private nonisolated func alertPresentingHost<A: View, T>(
        title: Text,
        isPresented: Binding<Bool>,
        presenting data: T?,
        actions: (T) -> A,
        message: (T) -> Text?
    ) -> some View {
        let data = isPresented.wrappedValue ? data : nil
        return background {
            AlertHost(
                isPresented: isPresented,
                title: data.map { _ in title },
                message: data.flatMap(message),
                buttons: [],
                actions: data.map(actions)
            )
        }
    }

    public nonisolated func alert<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresentingHost(
            title: Text(titleKey),
            isPresented: isPresented,
            presenting: data,
            actions: actions,
            message: { message($0) as? Text }
        )
    }

    @_disfavoredOverload
    public nonisolated func alert<S: StringProtocol, A: View, M: View, T>(
        _ title: S,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresentingHost(
            title: Text(title),
            isPresented: isPresented,
            presenting: data,
            actions: actions,
            message: { message($0) as? Text }
        )
    }

    public nonisolated func alert<A: View, M: View, T>(
        _ title: Text,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alertPresentingHost(
            title: title,
            isPresented: isPresented,
            presenting: data,
            actions: actions,
            message: { message($0) as? Text }
        )
    }

    public nonisolated func alert<A: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresentingHost(title: Text(titleKey), isPresented: isPresented, presenting: data, actions: actions) { _ in nil }
    }

    @_disfavoredOverload
    public nonisolated func alert<S: StringProtocol, A: View, T>(
        _ title: S,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresentingHost(title: Text(title), isPresented: isPresented, presenting: data, actions: actions) { _ in nil }
    }

    public nonisolated func alert<A: View, T>(
        _ title: Text,
        isPresented: Binding<Bool>,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        alertPresentingHost(title: title, isPresented: isPresented, presenting: data, actions: actions) { _ in nil }
    }
}

enum AlertKeyEquivalent {
    case standard
    case escape
}

struct AlertAction {
    var title: String
    var role: ButtonRole?
    var keyEquivalent: AlertKeyEquivalent?
    var isEnabled: Bool
    var perform: (() -> Void)?
}

struct AlertActionsKey: HostPreferenceKey {
    static var defaultValue: [AlertAction] { [] }

    static func reduce(value: inout [AlertAction], nextValue: () -> [AlertAction]) {
        value.append(contentsOf: nextValue())
    }
}

struct DialogSuppression {
    var titleKey: LocalizedStringKey
    var isSuppressed: Binding<Bool>
}

private struct DialogSuppressionKey: EnvironmentKey {
    static var defaultValue: DialogSuppression? { nil }
}

extension EnvironmentValues {
    var dialogSuppression: DialogSuppression? {
        get { self[DialogSuppressionKey.self] }
        set { self[DialogSuppressionKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Gives the alerts and dialogs of this view a checkbox to not be asked again.
    public nonisolated func dialogSuppressionToggle(
        _ titleKey: LocalizedStringKey,
        isSuppressed: Binding<Bool>
    ) -> some View {
        environment(\.dialogSuppression, DialogSuppression(titleKey: titleKey, isSuppressed: isSuppressed))
    }
}

private struct CollectsAlertActionsKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    var collectsAlertActions: Bool {
        get { self[CollectsAlertActionsKey.self] }
        set { self[CollectsAlertActionsKey.self] = newValue }
    }
}

@available(OpenSwiftUI_v3_0, *)
struct AlertActionPreference<Label: View>: View {
    @Environment(\.self) private var environment
    var label: Label
    var role: ButtonRole?
    var action: () -> Void

    var body: some View {
        let keyEquivalent: AlertKeyEquivalent? = switch environment.keyboardShortcut {
        case .defaultAction: .standard
        case .cancelAction: .escape
        default: nil
        }
        let actions = (label as? Text).map {
            [AlertAction(
                title: $0.resolveString(in: environment),
                role: role,
                keyEquivalent: keyEquivalent,
                isEnabled: environment.isEnabled,
                perform: action
            )]
        } ?? []
        label.preference(key: AlertActionsKey.self, value: actions)
    }
}

@available(OpenSwiftUI_v1_0, *)
private struct AlertHost<Actions: View>: NSViewRepresentable, NonDrawingPlatformView {
    var isPresented: Binding<Bool>
    var itemID: AnyHashable? = nil
    var title: Text?
    var message: Text?
    var buttons: [Alert.Button]
    var actions: Actions?

    static func _modifyBridgedViewInputs(_ inputs: inout _ViewInputs) {
        inputs.preferences.keys = PreferenceKeys()
    }

    func makeNSView(context: Context) -> AnchorView {
        AnchorView()
    }

    func updateNSView(_ view: AnchorView, context: Context) {
        // A host gets this only later, and a change made until then must still reach the anchor.
        context.environment.dependOnAllValues()
        view.configuration = (self, context.environment)
        view.scheduleUpdate()
    }

    static func dismantleNSView(_ view: AnchorView, coordinator: ()) {
        view.configuration = nil
        view.close()
    }

    final class AnchorView: NSView {
        var configuration: (AlertHost, EnvironmentValues)?
        private var alert: NSAlert?
        private var presentedItemID: AnyHashable?
        private weak var presentingWindow: NSWindow?
        private var updateScheduled = false

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            NotificationCenter.default.removeObserver(self, name: NSWindow.didEndSheetNotification, object: window)
            if newWindow !== window {
                close()
            }
            super.viewWillMove(toWindow: newWindow)
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window {
                NotificationCenter.default.addObserver(
                    self, selector: #selector(sheetEnded(_:)),
                    name: NSWindow.didEndSheetNotification, object: window
                )
            }
            scheduleUpdate()
        }

        @objc private func sheetEnded(_ notification: Notification) {
            scheduleUpdate()
        }

        func scheduleUpdate() {
            guard !updateScheduled else { return }
            updateScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.updateScheduled = false
                self.updatePresentation()
            }
        }

        func close() {
            guard let alert else { return }
            self.alert = nil
            presentedItemID = nil
            presentingWindow?.endSheet(alert.window)
            presentingWindow = nil
        }

        private func updatePresentation() {
            guard let (configuration, environment) = configuration,
                  configuration.isPresented.wrappedValue,
                  let title = configuration.title,
                  let window else {
                close()
                return
            }
            if alert != nil, presentedItemID != configuration.itemID {
                close()
                return
            }
            guard alert == nil, window.attachedSheet == nil else { return }

            let alert = NSAlert()
            alert.messageText = title.resolveString(in: environment)
            alert.informativeText = configuration.message?.resolveString(in: environment) ?? ""
            let actions = resolveActions(from: configuration, in: environment)
            installButtons(actions, on: alert)
            let suppression = environment.dialogSuppression
            if let suppression {
                alert.showsSuppressionButton = true
                alert.suppressionButton?.title = Text(suppression.titleKey).resolveString(in: environment)
                alert.suppressionButton?.state = suppression.isSuppressed.wrappedValue ? .on : .off
            }
            self.alert = alert
            presentedItemID = configuration.itemID
            presentingWindow = window

            alert.beginSheetModal(for: window) { [weak self, weak alert] response in
                guard let self, let alert, self.alert === alert else { return }
                self.alert = nil
                self.presentedItemID = nil
                self.presentingWindow = nil
                let index = response.rawValue - firstAlertButtonReturnValue
                // Cancelling leaves the binding as it was; any other button writes the checkbox to it. Seen on macOS 26.
                if let suppression, let button = alert.suppressionButton,
                   actions.indices.contains(index), actions[index].role != .cancel {
                    suppression.isSuppressed.wrappedValue = button.state == .on
                }
                if actions.indices.contains(index) {
                    actions[index].perform?()
                }
                self.configuration?.0.isPresented.wrappedValue = false
            }
        }

        private func resolveActions(from configuration: AlertHost, in environment: EnvironmentValues) -> [AlertAction] {
            if let actions = configuration.actions {
                let reader = NSHostingView(rootView: actions.environment(\.collectsAlertActions, true))
                reader.environmentOverride = environment
                return Update.ensure {
                    reader.updateGraph()
                    return reader.viewGraph.preferenceValue(AlertActionsKey.self)
                }
            }
            return configuration.buttons.map { button in
                let title = button.label?.resolveString(in: environment) ??
                    Bundle(for: NSAlert.self).localizedString(forKey: "Cancel", value: "Cancel", table: nil)
                return AlertAction(title: title, role: button.role, keyEquivalent: nil, isEnabled: true, perform: button.action)
            }
        }

        private func installButtons(_ actions: [AlertAction], on alert: NSAlert) {
            let defaultIndex = actions.firstIndex { $0.isEnabled && $0.keyEquivalent == .standard }
                ?? actions.firstIndex { $0.isEnabled && $0.role != .cancel && $0.role != .destructive }
                ?? actions.firstIndex { $0.isEnabled && $0.role == .cancel }
                ?? actions.firstIndex { $0.isEnabled }
            let cancelIndex = actions.firstIndex { $0.isEnabled && $0.keyEquivalent == .escape }
                ?? actions.firstIndex { $0.isEnabled && $0.role == .cancel && $0.keyEquivalent == nil }
            for (index, action) in actions.enumerated() {
                let button = alert.addButton(withTitle: action.title)
                button.isEnabled = action.isEnabled
                if #available(macOS 11.0, *) {
                    button.hasDestructiveAction = action.role == .destructive
                }
                if index == defaultIndex {
                    button.keyEquivalent = "\r"
                } else if index == cancelIndex {
                    button.keyEquivalent = "\u{1b}"
                } else {
                    button.keyEquivalent = ""
                }
            }
        }
    }
}

// AppKit assigns successive modal response codes beginning at its first alert button return.
private let firstAlertButtonReturnValue = 1000

@available(OpenSwiftUI_v3_0, *)
extension View {
    private func confirmationDialogHost<A: View>(
        title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility,
        @ViewBuilder actions: () -> A
    ) -> some View {
        let resolvedTitle = titleVisibility == .hidden ? Text(verbatim: "") : title
        return background {
            AlertHost(
                isPresented: isPresented,
                title: resolvedTitle,
                message: nil,
                buttons: [],
                actions: actions()
            )
        }
    }

    private func confirmationDialogHost<A: View, M: View>(
        title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        let resolvedTitle = titleVisibility == .hidden ? Text(verbatim: "") : title
        return background {
            AlertHost(
                isPresented: isPresented,
                title: resolvedTitle,
                message: message() as? Text,
                buttons: [],
                actions: actions()
            )
        }
    }

    private func confirmationDialogHost<A: View, T>(
        title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility,
        presenting data: T?,
        actions: (T) -> A
    ) -> some View {
        let resolvedTitle = titleVisibility == .hidden ? Text(verbatim: "") : title
        return background {
            AlertHost(
                isPresented: isPresented,
                title: data.map { _ in resolvedTitle },
                message: nil,
                buttons: [],
                actions: data.map { actions($0) }
            )
        }
    }

    private func confirmationDialogHost<A: View, M: View, T>(
        title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility,
        presenting data: T?,
        actions: (T) -> A,
        message: (T) -> M
    ) -> some View {
        let resolvedTitle = titleVisibility == .hidden ? Text(verbatim: "") : title
        return background {
            AlertHost(
                isPresented: isPresented,
                title: data.map { _ in resolvedTitle },
                message: data.flatMap { message($0) as? Text },
                buttons: [],
                actions: data.map { actions($0) }
            )
        }
    }

    public nonisolated func confirmationDialog<A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialogHost(
            title: Text(titleKey),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            actions: actions
        )
    }

    @_disfavoredOverload
    public nonisolated func confirmationDialog<S: StringProtocol, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialogHost(
            title: Text(title),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            actions: actions
        )
    }

    public nonisolated func confirmationDialog<A: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialogHost(
            title: title,
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            actions: actions
        )
    }

    public nonisolated func confirmationDialog<A: View, M: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialogHost(
            title: Text(titleKey),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            actions: actions,
            message: message
        )
    }

    @_disfavoredOverload
    public nonisolated func confirmationDialog<S: StringProtocol, A: View, M: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialogHost(
            title: Text(title),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            actions: actions,
            message: message
        )
    }

    public nonisolated func confirmationDialog<A: View, M: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A,
        @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialogHost(
            title: title,
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            actions: actions,
            message: message
        )
    }

    public nonisolated func confirmationDialog<A: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationDialogHost(
            title: Text(titleKey),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            presenting: data,
            actions: actions
        )
    }

    @_disfavoredOverload
    public nonisolated func confirmationDialog<S: StringProtocol, A: View, T>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationDialogHost(
            title: Text(title),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            presenting: data,
            actions: actions
        )
    }

    public nonisolated func confirmationDialog<A: View, T>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationDialogHost(
            title: title,
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            presenting: data,
            actions: actions
        )
    }

    public nonisolated func confirmationDialog<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationDialogHost(
            title: Text(titleKey),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            presenting: data,
            actions: actions,
            message: message
        )
    }

    @_disfavoredOverload
    public nonisolated func confirmationDialog<S: StringProtocol, A: View, M: View, T>(
        _ title: S,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationDialogHost(
            title: Text(title),
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            presenting: data,
            actions: actions,
            message: message
        )
    }

    public nonisolated func confirmationDialog<A: View, M: View, T>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: T?,
        @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationDialogHost(
            title: title,
            isPresented: isPresented,
            titleVisibility: titleVisibility,
            presenting: data,
            actions: actions,
            message: message
        )
    }
}

@available(OpenSwiftUI_v3_0, *)
extension View {
    public nonisolated func alert<A: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A
    ) -> some View {
        alert(Text(titleKey), isPresented: isPresented, actions: actions)
    }

    @_disfavoredOverload
    public nonisolated func alert<S: StringProtocol, A: View>(
        _ title: S,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A
    ) -> some View {
        alert(Text(title), isPresented: isPresented, actions: actions)
    }

    public nonisolated func alert<A: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> A
    ) -> some View {
        background {
            AlertHost(
                isPresented: isPresented,
                title: title,
                message: nil,
                buttons: [],
                actions: actions()
            )
        }
    }
}
#endif
