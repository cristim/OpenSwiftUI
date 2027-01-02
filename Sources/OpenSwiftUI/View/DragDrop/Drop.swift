// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
public import OpenSwiftUICore
public import UniformTypeIdentifiers
public import Foundation
import AppKit

/// The kind of operation a drop performs.
@available(OpenSwiftUI_v1_4, *)
public enum DropOperation: Sendable {
    case cancel
    case forbidden
    case copy
    case move
}

/// What a drop destination proposes to do with a drop.
@available(OpenSwiftUI_v1_4, *)
public struct DropProposal: Sendable {
    public let operation: DropOperation

    public init(operation: DropOperation) {
        self.operation = operation
    }
}

/// The state of a drag that is over a drop destination.
@available(OpenSwiftUI_v1_4, *)
public struct DropInfo {
    /// The position of the drag in the destination's coordinates.
    public var location: CGPoint

    fileprivate var pasteboard: NSPasteboard

    public func hasItemsConforming(to contentTypes: [UTType]) -> Bool {
        dropTypes(on: pasteboard).contains { conforms($0, to: contentTypes) }
    }

    /// One provider per pasteboard item that has a matching representation. The data is read now, because the
    /// pasteboard is only valid while the drop is in progress.
    public func itemProviders(for contentTypes: [UTType]) -> [NSItemProvider] {
        dropItemProviders(from: pasteboard, for: contentTypes)
    }
}

/// An object that decides about and performs drops on a view.
@available(OpenSwiftUI_v1_4, *)
@MainActor
@preconcurrency
public protocol DropDelegate {
    func validateDrop(info: DropInfo) -> Bool

    func performDrop(info: DropInfo) -> Bool

    func dropEntered(info: DropInfo)

    func dropUpdated(info: DropInfo) -> DropProposal?

    func dropExited(info: DropInfo)
}

@available(OpenSwiftUI_v1_4, *)
extension DropDelegate {
    public func validateDrop(info: DropInfo) -> Bool { true }

    public func dropEntered(info: DropInfo) {}

    public func dropUpdated(info: DropInfo) -> DropProposal? { nil }

    public func dropExited(info: DropInfo) {}
}

@available(OpenSwiftUI_v2_0, *)
extension View {
    /// Accepts dragged items of the given types on this view.
    nonisolated public func onDrop(
        of supportedContentTypes: [UTType],
        isTargeted: Binding<Bool>?,
        perform action: @escaping (_ providers: [NSItemProvider]) -> Bool
    ) -> some View {
        onDrop(of: supportedContentTypes, isTargeted: isTargeted) { providers, _ in action(providers) }
    }

    /// Accepts dragged items of the given types on this view, and tells `action` where they were dropped.
    nonisolated public func onDrop(
        of supportedContentTypes: [UTType],
        isTargeted: Binding<Bool>?,
        perform action: @escaping (_ providers: [NSItemProvider], _ location: CGPoint) -> Bool
    ) -> some View {
        dropTarget(of: supportedContentTypes, isTargeted: { isTargeted?.wrappedValue = $0 }, perform: action)
    }

    /// Lets a delegate handle drags of the given types over this view.
    nonisolated public func onDrop(
        of supportedContentTypes: [UTType],
        delegate: any DropDelegate
    ) -> some View {
        overlay {
            DropHost(contentTypes: supportedContentTypes, handler: .delegate(delegate))
        }
    }
}

extension View {
    nonisolated func dropTarget(
        of contentTypes: [UTType],
        isTargeted: @escaping (Bool) -> Void,
        perform action: @escaping ([NSItemProvider], CGPoint) -> Bool
    ) -> some View {
        overlay {
            DropHost(contentTypes: contentTypes, handler: .closure(isTargeted: isTargeted, perform: action))
        }
    }
}

// MARK: - Pasteboard

private func dropTypes(on pasteboard: NSPasteboard) -> [String] {
    (pasteboard.pasteboardItems ?? []).flatMap { $0.types.map(\.rawValue) }
}

private func conforms(_ identifier: String, to contentTypes: [UTType]) -> Bool {
    if identifier == "NSFilenamesPboardType" {
        return contentTypes.contains { UTType.fileURL.conforms(to: $0) }
    }
    guard let type = UTType(identifier) else {
        return contentTypes.contains { $0.identifier == identifier }
    }
    return contentTypes.contains { type.conforms(to: $0) }
}

private func dropItemProviders(from pasteboard: NSPasteboard, for contentTypes: [UTType]) -> [NSItemProvider] {
    (pasteboard.pasteboardItems ?? []).compactMap { item in
        let provider = NSItemProvider()
        var registered = false
        for type in item.types where conforms(type.rawValue, to: contentTypes) {
            guard let data = item.data(forType: type) else { continue }
            provider.registerDataRepresentation(forTypeIdentifier: type.rawValue, visibility: .all) { completion in
                completion(data, nil)
                return nil
            }
            registered = true
        }
        return registered ? provider : nil
    }
}

// AppKit matches the registered type names exactly, so common concrete types are registered beside the abstract
// types a destination asks for.
private func registrationTypes(for contentTypes: [UTType]) -> [String] {
    var result: [String] = []
    for type in contentTypes {
        result.append(type.identifier)
        let concrete: [UTType] = [.fileURL, .utf8PlainText, .plainText, .png, .jpeg, .tiff, .gif, .pdf, .url, .rtf]
        result += concrete.filter { $0.conforms(to: type) }.map(\.identifier)
        if UTType.fileURL.conforms(to: type) {
            result.append("NSFilenamesPboardType")
        }
    }
    return result
}

// MARK: - Destination view

private enum DropHandler {
    case closure(isTargeted: (Bool) -> Void, perform: ([NSItemProvider], CGPoint) -> Bool)
    case delegate(any DropDelegate)
}

private struct DropHost: NSViewRepresentable, NonDrawingPlatformView {
    var contentTypes: [UTType]
    var handler: DropHandler

    func makeNSView(context: Context) -> DropTargetView {
        DropTargetView()
    }

    func updateNSView(_ view: DropTargetView, context: Context) {
        view.handler = handler
        // Finding the concrete types asks the type database, too slow for every update.
        guard view.contentTypes != contentTypes else { return }
        view.contentTypes = contentTypes
        view.registerWithDestination()
    }
}

/// Marks the area of one drop destination. It takes no events itself: the enclosing hosting view is the AppKit
/// dragging destination and forwards to the marker under the pointer.
final class DropTargetView: NSView {
    fileprivate var contentTypes: [UTType] = []
    fileprivate var handler: DropHandler?
    fileprivate var isCurrent = false
    fileprivate var isValidated = false
    fileprivate var operation: NSDragOperation = []

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        registerWithDestination()
    }

    fileprivate func registerWithDestination() {
        var view = superview
        while let candidate = view, !(candidate is any DropDestinationContainer) {
            view = candidate.superview
        }
        guard let view else { return }
        let types = dropTargets(in: view).flatMap { registrationTypes(for: $0.contentTypes) }
        view.registerForDraggedTypes(Array(Set(types)).map { NSPasteboard.PasteboardType($0) })
    }

    private func info(for sender: any NSDraggingInfo) -> DropInfo {
        DropInfo(location: convert(sender.location, from: nil), pasteboard: sender.pasteboard)
    }

    @MainActor
    fileprivate func enter(_ sender: any NSDraggingInfo) {
        isCurrent = true
        isValidated = false
        switch handler {
        case let .closure(isTargeted, _):
            operation = .copy
            isTargeted(true)
        case let .delegate(delegate):
            let info = info(for: sender)
            guard delegate.validateDrop(info: info) else {
                operation = []
                return
            }
            isValidated = true
            delegate.dropEntered(info: info)
            update(sender)
        case nil:
            operation = []
        }
    }

    @MainActor
    fileprivate func update(_ sender: any NSDraggingInfo) {
        guard case let .delegate(delegate) = handler, isValidated else { return }
        switch delegate.dropUpdated(info: info(for: sender))?.operation {
        case .copy, nil: operation = .copy
        case .move: operation = .move
        case .cancel, .forbidden: operation = []
        }
    }

    @MainActor
    fileprivate func exit(_ sender: (any NSDraggingInfo)?) {
        isCurrent = false
        switch handler {
        case let .closure(isTargeted, _):
            isTargeted(false)
        case let .delegate(delegate):
            if let sender, isValidated {
                delegate.dropExited(info: info(for: sender))
            }
        case nil:
            break
        }
    }

    @MainActor
    fileprivate func perform(_ sender: any NSDraggingInfo) -> Bool {
        defer { isCurrent = false }
        switch handler {
        case let .closure(isTargeted, action):
            isTargeted(false)
            let info = info(for: sender)
            return action(info.itemProviders(for: contentTypes), info.location)
        case let .delegate(delegate):
            return delegate.performDrop(info: info(for: sender))
        case nil:
            return false
        }
    }
}

// Darling declares both as methods, macOS as properties.
private extension NSDraggingInfo {
    #if OPENSWIFTUI_DARLING
    var location: NSPoint { draggingLocation() }
    var pasteboard: NSPasteboard { draggingPasteboard()! }
    #else
    var location: NSPoint { draggingLocation }
    var pasteboard: NSPasteboard { draggingPasteboard }
    #endif
}

// MARK: - Container

/// The hosting view, seen without its generic parameter.
protocol DropDestinationContainer: NSView {}

private func dropTargets(in view: NSView) -> [DropTargetView] {
    view.subviews.flatMap { child in
        (child as? DropTargetView).map { [$0] } ?? dropTargets(in: child)
    }
}

@MainActor
enum DropRouter {
    /// Moves the drag to the smallest destination under the pointer and returns what it accepts.
    static func update(in container: NSView, _ sender: any NSDraggingInfo) -> NSDragOperation {
        let types = dropTypes(on: sender.pasteboard)
        let targets = dropTargets(in: container)
        let target = targets
            .filter { target in
                target.bounds.contains(target.convert(sender.location, from: nil)) &&
                    types.contains { conforms($0, to: target.contentTypes) }
            }
            .min { $0.bounds.width * $0.bounds.height < $1.bounds.width * $1.bounds.height }
        for other in targets where other.isCurrent && other !== target {
            other.exit(sender)
        }
        guard let target else { return [] }
        if target.isCurrent {
            target.update(sender)
        } else {
            target.enter(sender)
        }
        return target.operation
    }

    static func exit(in container: NSView, _ sender: (any NSDraggingInfo)?) {
        for target in dropTargets(in: container) where target.isCurrent {
            target.exit(sender)
        }
    }

    static func perform(in container: NSView, _ sender: any NSDraggingInfo) -> Bool {
        guard let target = dropTargets(in: container).first(where: { $0.isCurrent && $0.operation != [] })
        else { return false }
        return target.perform(sender)
    }
}
#endif
