//
//  ScrollPosition.swift
//  OpenSwiftUICore

public import OpenCoreGraphicsShims

/// Where a scroll view is scrolled within its content.
///
/// Pass a binding to a value of this type to ``View/scrollPosition(_:anchor:)``, and
/// change the value to scroll:
///
///     @State private var position = ScrollPosition(idType: Item.ID.self)
///
///     ScrollView {
///         // ...
///     }
///     .scrollPosition($position)
///
///     Button("Scroll to top") { position.scrollTo(y: 0) }
///
/// When the user scrolls, the value no longer has the offset it was given.
@available(OpenSwiftUI_v6_0, *)
public struct ScrollPosition: Equatable, Sendable {
    package enum Storage: Equatable, Sendable {
        case automatic
        case y(CGFloat)
        /// The user has scrolled since the position was set.
        case user
    }

    // Two positions with different ID types are not equal.
    private let idType: ObjectIdentifier

    package var storage: Storage = .automatic

    /// Creates a position which leaves it to the scroll view where to be.
    ///
    /// - Parameter idType: The type of the IDs of the views in a scroll target layout. There
    ///   are no scroll target layouts yet, so the position is not updated with such an ID.
    public init(idType: (some Hashable & Sendable).Type = Never.self) {
        self.idType = ObjectIdentifier(idType)
    }

    /// Scrolls to a vertical content offset, as far as the size of the content allows.
    ///
    /// The horizontal offset becomes that of the leading end of the content.
    public mutating func scrollTo(y: CGFloat) {
        storage = .y(y)
    }
}
