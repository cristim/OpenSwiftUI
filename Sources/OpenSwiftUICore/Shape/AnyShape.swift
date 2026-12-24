// Copyright (C) 2026 Lubos Dolezel

public import Foundation

/// A type-erased shape.
///
/// SwiftUI declares this type frozen with one stored reference to a box that holds the shape, so
/// clients built against it copy and pass it as that one reference; its layout here is the same.
/// The wrapped shape's animatable data is not forwarded, so a change to it is not interpolated.
@available(OpenSwiftUI_v4_0, *)
@frozen
public struct AnyShape: Shape, @unchecked Sendable {
    internal var storage: AnyShapeBox

    public init<S: Shape>(_ shape: S) {
        storage = ShapeBox(shape)
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        storage.path(in: rect)
    }

    nonisolated public var layoutDirectionBehavior: LayoutDirectionBehavior {
        storage.layoutDirectionBehavior
    }

    nonisolated public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        storage.sizeThatFits(proposal)
    }
}

/// The box of an `AnyShape`: a class, so that `AnyShape` stores a single reference.
@available(OpenSwiftUI_v4_0, *)
@usableFromInline
internal class AnyShapeBox: @unchecked Sendable {
    nonisolated func path(in rect: CGRect) -> Path {
        preconditionFailure("AnyShapeBox is abstract")
    }

    nonisolated var layoutDirectionBehavior: LayoutDirectionBehavior {
        preconditionFailure("AnyShapeBox is abstract")
    }

    nonisolated func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        preconditionFailure("AnyShapeBox is abstract")
    }

    @usableFromInline
    deinit {}
}

@available(OpenSwiftUI_v4_0, *)
private final class ShapeBox<S: Shape>: AnyShapeBox, @unchecked Sendable {
    let shape: S

    init(_ shape: S) {
        self.shape = shape
    }

    nonisolated override func path(in rect: CGRect) -> Path {
        shape.path(in: rect)
    }

    nonisolated override var layoutDirectionBehavior: LayoutDirectionBehavior {
        shape.layoutDirectionBehavior
    }

    nonisolated override func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        shape.sizeThatFits(proposal)
    }
}
