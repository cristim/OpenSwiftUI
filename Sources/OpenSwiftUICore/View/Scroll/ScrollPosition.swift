//
//  ScrollPosition.swift
//  OpenSwiftUICore

public import Foundation

/// The position of a scroll view: a view, an edge or an offset that was asked for, or where the user scrolled to.
public struct ScrollPosition: Equatable, Sendable {
    private struct ViewID: Equatable, Sendable {
        var value: any Hashable & Sendable

        static func == (a: ViewID, b: ViewID) -> Bool {
            func erased(_ value: some Hashable) -> AnyHashable { AnyHashable(value) }
            return erased(a.value) == erased(b.value)
        }
    }

    private enum Target: Equatable, Sendable {
        case automatic
        case edge(Edge)
        case offset(x: CGFloat?, y: CGFloat?)
        case view(ViewID, anchor: UnitPoint?)
        case user(ViewID?)
    }

    private var target: Target
    /// The type of the IDs to look for when the user scrolls.
    package private(set) var idType: any (Hashable & Sendable).Type

    private init(idType: any (Hashable & Sendable).Type, target: Target) {
        self.idType = idType
        self.target = target
    }

    public static func == (a: ScrollPosition, b: ScrollPosition) -> Bool {
        a.target == b.target && a.idType == b.idType
    }
}

@available(OpenSwiftUI_v6_0, *)
extension ScrollPosition {
    /// Creates the automatic position, where a scroll view starts.
    public init<ID>(idType: ID.Type = Never.self) where ID: Hashable, ID: Sendable {
        self.init(idType: idType, target: .automatic)
    }

    /// Creates a position at a view.
    public init<ID>(id: ID, anchor: UnitPoint? = nil) where ID: Hashable, ID: Sendable {
        self.init(idType: ID.self, target: .view(ViewID(value: id), anchor: anchor))
    }

    /// Creates a position at an edge of the content.
    public init<ID>(idType: ID.Type = Never.self, edge: Edge) where ID: Hashable, ID: Sendable {
        self.init(idType: idType, target: .edge(edge))
    }

    /// Creates a position at an offset into the content.
    public init<ID>(idType: ID.Type = Never.self, point: CGPoint) where ID: Hashable, ID: Sendable {
        self.init(idType: idType, target: .offset(x: point.x, y: point.y))
    }

    /// Creates a position at an offset into the content.
    public init<ID>(idType: ID.Type = Never.self, x: CGFloat, y: CGFloat) where ID: Hashable, ID: Sendable {
        self.init(idType: idType, target: .offset(x: x, y: y))
    }

    /// Creates a position at a horizontal offset into the content.
    public init<ID>(idType: ID.Type = Never.self, x: CGFloat) where ID: Hashable, ID: Sendable {
        self.init(idType: idType, target: .offset(x: x, y: nil))
    }

    /// Creates a position at a vertical offset into the content.
    public init<ID>(idType: ID.Type = Never.self, y: CGFloat) where ID: Hashable, ID: Sendable {
        self.init(idType: idType, target: .offset(x: nil, y: y))
    }

    /// Moves to a view.
    public mutating func scrollTo(id: some Hashable & Sendable, anchor: UnitPoint? = nil) {
        target = .view(ViewID(value: id), anchor: anchor)
    }

    /// Moves to an edge of the content.
    public mutating func scrollTo(edge: Edge) {
        target = .edge(edge)
    }

    /// Moves to an offset into the content.
    public mutating func scrollTo(point: CGPoint) {
        target = .offset(x: point.x, y: point.y)
    }

    /// Moves to an offset into the content.
    public mutating func scrollTo(x: CGFloat, y: CGFloat) {
        target = .offset(x: x, y: y)
    }

    /// Moves to a horizontal offset into the content.
    public mutating func scrollTo(x: CGFloat) {
        target = .offset(x: x, y: nil)
    }

    /// Moves to a vertical offset into the content.
    public mutating func scrollTo(y: CGFloat) {
        target = .offset(x: nil, y: y)
    }

    /// Whether the user has scrolled since the position was last set. Setting `true` gives up the edge or
    /// offset that was asked for and keeps the view ID, which then no longer holds.
    public var isPositionedByUser: Bool {
        get {
            if case .user = target { true } else { false }
        }
        set {
            if newValue {
                target = .user(viewID.map { ViewID(value: $0) })
            } else if case let .user(id) = target {
                // GUESS: giving the position back asks for the view that the user left it at.
                target = id.map { .view($0, anchor: nil) } ?? .automatic
            }
        }
    }

    /// The edge that was asked for.
    public var edge: Edge? {
        if case let .edge(edge) = target { edge } else { nil }
    }

    /// The offset that was asked for along both axes.
    public var point: CGPoint? {
        if case let .offset(x?, y?) = target { CGPoint(x: x, y: y) } else { nil }
    }

    /// The horizontal offset that was asked for.
    @available(OpenSwiftUI_v7_0, *)
    public var x: CGFloat? {
        if case let .offset(x, _) = target { x } else { nil }
    }

    /// The vertical offset that was asked for.
    @available(OpenSwiftUI_v7_0, *)
    public var y: CGFloat? {
        if case let .offset(_, y) = target { y } else { nil }
    }

    /// The ID of the view that was asked for, or that the user scrolled to.
    public var viewID: (any Hashable & Sendable)? {
        switch target {
        case let .view(id, _): id.value
        case let .user(id): id?.value
        default: nil
        }
    }

    /// The ID of the view that was asked for, or that the user scrolled to, if it has the given type.
    public func viewID<T>(type: T.Type) -> T? where T: Hashable, T: Sendable {
        viewID as? T
    }
}

extension ScrollPosition {
    package mutating func setByUser(viewID: (any Hashable & Sendable)?) {
        target = .user(viewID.map { ViewID(value: $0) })
    }

    /// Asks for this position. The automatic one and one by the user leave the scroll view where it is.
    /// An edge or a view is held while content and sizes change, an offset is asked for once.
    package func apply(to registry: ScrollAnchorRegistry, anchor: UnitPoint?, layoutDirection: LayoutDirection) {
        registry.releaseHeldRequest()
        switch target {
        case .automatic, .user:
            break
        case let .edge(edge):
            // Clamped to the content when it takes effect.
            let end = CGFloat.greatestFiniteMagnitude
            let isLeft = (edge == .leading) == (layoutDirection == .leftToRight)
            switch edge {
            case .top: registry.scroll(toX: nil, y: 0, isHeld: true)
            case .bottom: registry.scroll(toX: nil, y: end, isHeld: true)
            case .leading, .trailing: registry.scroll(toX: isLeft ? 0 : end, y: nil, isHeld: true)
            }
        case let .offset(x, y):
            registry.scroll(toX: x, y: y)
        case let .view(id, ownAnchor):
            func scroll(to id: some Hashable) {
                registry.scroll(toID: id, anchor: ownAnchor ?? anchor, isHeld: true)
            }
            scroll(to: id.value)
        }
    }
}
