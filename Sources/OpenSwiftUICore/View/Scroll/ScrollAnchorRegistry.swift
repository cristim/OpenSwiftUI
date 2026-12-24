//
//  ScrollAnchorRegistry.swift
//  OpenSwiftUICore

package import Foundation
package import OpenAttributeGraphShims
package import OpenCoreGraphicsShims

/// A platform view whose pending updates a scroll request can apply early.
@MainActor
package protocol ScrollAnchorHost: AnyObject {
    func layoutForScrolling()
}

/// A platform scroll view that a `ScrollViewProxy` can move.
@MainActor
package protocol ScrollAnchorViewport: ScrollAnchorHost {
    /// The graph which hosts the scrolled content.
    var anchorGraph: ViewGraph { get }
    func updateAnchorGraph()
    func scroll(to rect: CGRect, anchor: UnitPoint?)
    func scroll(toContentOffset offset: CGPoint)
    /// The visible part of the content.
    var visibleContentRect: CGRect { get }
    var axes: Axis.Set { get }
    /// The innermost registry that reaches this scroll view.
    var registry: ScrollAnchorRegistry? { get }
}

/// Weak references to a dynamic layout container whose children may be scroll targets.
package struct ScrollAnchorContainer {
    var info: WeakAttribute<DynamicContainer.Info>
    var geometries: WeakAttribute<[ViewGeometry]>
    var transform: WeakAttribute<ViewTransform>
    var environment: WeakAttribute<EnvironmentValues>
}

extension ViewGraph {
    package func registerScrollAnchorContainer(
        info: Attribute<DynamicContainer.Info>,
        geometries: Attribute<[ViewGeometry]>,
        transform: Attribute<ViewTransform>,
        environment: Attribute<EnvironmentValues>
    ) {
        // Pruning only after the list doubles keeps registration linear.
        if scrollAnchorContainers.count > 2 * liveScrollAnchorContainerCount {
            scrollAnchorContainers.removeAll { $0.info.attribute == nil }
            liveScrollAnchorContainerCount = scrollAnchorContainers.count
        }
        scrollAnchorContainers.append(ScrollAnchorContainer(
            info: WeakAttribute(info),
            geometries: WeakAttribute(geometries),
            transform: WeakAttribute(transform),
            environment: WeakAttribute(environment)
        ))
    }
}

/// The graph of the view that has this property. A body cannot ask for the current graph: it runs outside the update.
package struct ContainingViewGraph: DynamicProperty {
    package private(set) weak var value: ViewGraph?

    package init() {}

    package mutating func update() {
        value = ViewGraph.current
    }
}

/// Weak references to a dynamic layout container whose children may be scroll targets.
package struct ScrollAnchorContainer {
    var info: WeakAttribute<DynamicContainer.Info>
    var geometries: WeakAttribute<[ViewGeometry]>
    var transform: WeakAttribute<ViewTransform>
    var environment: WeakAttribute<EnvironmentValues>
}

extension ViewGraph {
    package func registerScrollAnchorContainer(
        info: Attribute<DynamicContainer.Info>,
        geometries: Attribute<[ViewGeometry]>,
        transform: Attribute<ViewTransform>,
        environment: Attribute<EnvironmentValues>
    ) {
        // Pruning only after the list doubles keeps registration linear.
        if scrollAnchorContainers.count > 2 * liveScrollAnchorContainerCount {
            scrollAnchorContainers.removeAll { $0.info.attribute == nil }
            liveScrollAnchorContainerCount = scrollAnchorContainers.count
        }
        scrollAnchorContainers.append(ScrollAnchorContainer(
            info: WeakAttribute(info),
            geometries: WeakAttribute(geometries),
            transform: WeakAttribute(transform),
            environment: WeakAttribute(environment)
        ))
    }
}

/// The scroll views and identified views reachable from one `ScrollViewReader`.
package final class ScrollAnchorRegistry {
    private struct Viewport {
        weak var value: (any ScrollAnchorViewport)?
    }

    private struct Request {
        var isRetry = false
        var isHeld = false
        let perform: @MainActor (any ScrollAnchorViewport) -> Bool
    }

    /// The registry of an enclosing reader, which also reaches everything registered here.
    package weak var parent: ScrollAnchorRegistry?
    /// The graph of the reader. Its pending update may create the scroll view.
    package weak var readerGraph: ViewGraph?
    /// Called when the user scrolled the first scroll view.
    package var userDidScroll: (@MainActor (any ScrollAnchorViewport) -> Void)?
    private var viewports: [Viewport] = []
    private var requests: [Request] = []
    /// The request that is repeated after each layout, until the user scrolls or another one replaces it.
    private var heldRequest: (@MainActor (any ScrollAnchorViewport) -> Bool)?
    private var isHeldRequestScheduled = false
    /// The scroll view that the held request last moved, which may be a nested one.
    private weak var heldViewport: (any ScrollAnchorViewport)?

    package init() {}

    @MainActor
    package func add(_ viewport: any ScrollAnchorViewport) {
        viewports.removeAll { $0.value == nil }
        if !viewports.contains(where: { $0.value === viewport }) {
            viewports.append(Viewport(value: viewport))
        }
        parent?.add(viewport)
    }

    /// Scrolls the first scroll view whose content has a view identified by `id`.
    package func scroll<ID>(toID id: ID, anchor: UnitPoint?, isHeld: Bool = false) where ID: Hashable {
        // Unowned, because a held request is stored in the registry.
        enqueue(isHeld: isHeld) { [unowned self] viewport in
            guard let rect = self.frame(of: id, in: viewport.anchorGraph) else { return false }
            viewport.scroll(to: rect, anchor: anchor)
            return true
        }
    }

    package func scroll(toRect rect: CGRect, anchor: UnitPoint?) {
        enqueue { viewport in
            viewport.scroll(to: rect, anchor: anchor)
            return true
        }
    }

    package func scroll(toContentOffset offset: CGPoint) {
        enqueue { viewport in
            viewport.scroll(toContentOffset: offset)
            return true
        }
    }

    /// Moves along the axes that have an offset.
    package func scroll(toX x: CGFloat?, y: CGFloat?, isHeld: Bool = false) {
        enqueue(isHeld: isHeld) { viewport in
            let current = viewport.visibleContentRect.origin
            viewport.scroll(toContentOffset: CGPoint(x: x ?? current.x, y: y ?? current.y))
            return true
        }
    }

    @MainActor
    package func viewportDidScroll(_ viewport: any ScrollAnchorViewport) {
        let isFirst = viewports.lazy.compactMap(\.value).first === viewport
        if isFirst || heldViewport === viewport {
            releaseHeldRequest()
        }
        if isFirst {
            userDidScroll?(viewport)
        }
        parent?.viewportDidScroll(viewport)
    }

    package func releaseHeldRequest() {
        heldRequest = nil
    }

    /// Content or sizes may have changed, so a held request applies again.
    @MainActor
    package func viewportDidLayout() {
        parent?.viewportDidLayout()
        guard heldRequest != nil, !isHeldRequestScheduled else { return }
        isHeldRequestScheduled = true
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.applyHeldRequest() }
        }
    }

    // Unlike `resolve`, this forces no layout: it would call `viewportDidLayout` again and never end.
    @MainActor
    private func applyHeldRequest() {
        isHeldRequestScheduled = false
        guard let heldRequest else { return }
        let targets = viewports.compactMap(\.value)
        Update.ensure {
            for viewport in targets {
                viewport.updateAnchorGraph()
            }
            for viewport in targets where heldRequest(viewport) {
                heldViewport = viewport
                break
            }
        }
    }

    // The target may only exist after the pending update, for example a row appended
    // by the same action, so requests wait for the next layout.
    private func enqueue(isHeld: Bool = false, _ perform: @escaping @MainActor (any ScrollAnchorViewport) -> Bool) {
        if isHeld {
            heldRequest = perform
        }
        if requests.isEmpty {
            scheduleResolve()
        }
        requests.append(Request(isHeld: isHeld, perform: perform))
    }

    private func scheduleResolve() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.resolve() }
        }
    }

    @MainActor
    private func resolve() {
        (readerGraph?.delegate as? any ScrollAnchorHost)?.layoutForScrolling()
        for viewport in viewports {
            viewport.value?.layoutForScrolling()
        }
        // Layout can create scroll views and add requests.
        let targets = viewports.compactMap(\.value)
        let pending = requests
        requests = []
        var retries: [Request] = []
        Update.ensure {
            for viewport in targets {
                viewport.updateAnchorGraph()
            }
            for request in pending {
                var isMatched = false
                for viewport in targets where !isMatched {
                    isMatched = request.perform(viewport)
                    if isMatched, request.isHeld {
                        heldViewport = viewport
                    }
                    // A later request, also one of a reader, wins over what an inner registry holds.
                    if isMatched, !request.isHeld {
                        var registry = viewport.registry
                        while let current = registry {
                            current.releaseHeldRequest()
                            registry = current.parent
                        }
                    }
                }
                // One more turn for a view which the layout above did not create yet.
                if !isMatched, !request.isRetry {
                    retries.append(Request(isRetry: true, isHeld: request.isHeld, perform: request.perform))
                }
            }
        }
        guard !retries.isEmpty else { return }
        if requests.isEmpty {
            scheduleResolve()
        }
        // Ahead of newer requests, so those still win.
        requests.insert(contentsOf: retries, at: 0)
    }

    private func isDescendant(of ancestor: ScrollAnchorRegistry) -> Bool {
        var current: ScrollAnchorRegistry? = self
        while let node = current {
            if node === ancestor { return true }
            current = node.parent
        }
        return false
    }

    /// The frame, in the hosted content's coordinates, of the view identified by `id`.
    private func frame<ID>(of id: ID, in graph: ViewGraph) -> CGRect? where ID: Hashable {
        firstResult(in: graph) { item, frame in
            item.containsID(id) ? frame() : nil
        }
    }

    /// The ID of a type whose view is visible. With an `anchor` it is the view nearest to it, comparing the
    /// point at `anchor` of both; without one the top-most view, or the leading-most one of a horizontal scroll view.
    // GUESS: the order among views that start at the same height or place.
    @MainActor
    package func viewID<ID>(
        ofType type: ID.Type,
        nearest anchor: UnitPoint?,
        in viewport: any ScrollAnchorViewport,
        layoutDirection: LayoutDirection
    ) -> (any Hashable & Sendable)? where ID: Hashable, ID: Sendable {
        var best: (id: ID, rank: (CGFloat, CGFloat))?
        // A user scroll arrives outside of an update.
        Update.ensure {
            viewport.updateAnchorGraph()
            let visible = viewport.visibleContentRect
            let isHorizontal = viewport.axes == .horizontal
            func rank(_ frame: CGRect) -> (CGFloat, CGFloat) {
                if let anchor {
                    let x = frame.minX + anchor.x * frame.width - (visible.minX + anchor.x * visible.width)
                    let y = frame.minY + anchor.y * frame.height - (visible.minY + anchor.y * visible.height)
                    return (hypot(x, y), 0)
                }
                let leading = layoutDirection == .leftToRight ? frame.minX : -frame.maxX
                return isHorizontal ? (leading, frame.minY) : (frame.minY, leading)
            }
            let _: Void? = firstResult(in: viewport.anchorGraph) { item, frame in
                guard let id: ID = item.explicitID(for: type), let frame = frame() else { return nil }
                let shown = frame.intersection(visible)
                guard shown.width > 0, shown.height > 0 else { return nil }
                let candidate = rank(frame)
                if best.map({ candidate < $0.rank }) ?? true {
                    best = (id, candidate)
                }
                return nil
            }
        }
        return best?.id
    }

    /// Goes through the views in the layout containers under this registry until `body` has a result.
    private func firstResult<Result>(
        in graph: ViewGraph,
        _ body: (_ViewList_ID, () -> CGRect?) -> Result?
    ) -> Result? {
        for container in graph.scrollAnchorContainers {
            guard let containerRegistry = container.environment.attribute?.value.scrollAnchorRegistry,
                  containerRegistry.isDescendant(of: self),
                  let info = container.info.attribute?.value,
                  let geometries = container.geometries.attribute?.value,
                  var transform = container.transform.attribute?.value
            else { continue }
            let activeCount = info.items.count - info.unusedCount - info.removedCount
            for item in info.items.prefix(activeCount) {
                guard let id = item.id else { continue }
                let result = body(id) {
                    var frame = CGRect.null
                    for index in Int(item.precedingViewCount) ..< Int(item.count) where index < geometries.count {
                        let geometry = geometries[index]
                        var rect = CGRect(origin: .zero, size: geometry.dimensions.size.value)
                        transform.appendPosition(geometry.origin)
                        rect.convert(to: .global, transform: transform)
                        frame = frame.union(rect)
                    }
                    guard !frame.isNull else { return nil }
                    // Both points come from the same root transform, so the host's place in
                    // the window cancels out.
                    let root = graph.transform.convert(.localToSpace(.global), point: .zero)
                    return frame.offsetBy(dx: -root.x, dy: -root.y)
                }
                if let result { return result }
            }
        }
        return nil
    }

    /// The content offset which places `rect` at `anchor`, or which moves the least
    /// to reveal it when `anchor` is `nil`. Only the scrollable `axes` change.
    package static func contentOffset(
        showing rect: CGRect,
        anchor: UnitPoint?,
        visible: CGRect,
        axes: Axis.Set
    ) -> CGPoint {
        func origin(
            _ start: CGFloat, _ length: CGFloat,
            _ visibleStart: CGFloat, _ visibleLength: CGFloat,
            _ anchor: CGFloat?
        ) -> CGFloat {
            if let anchor {
                return start + anchor * length - anchor * visibleLength
            }
            // Between these two, the view is wholly visible or fills the viewport.
            let end = start + length - visibleLength
            return min(max(visibleStart, min(start, end)), max(start, end))
        }
        var offset = visible.origin
        if axes.contains(.horizontal) {
            offset.x = origin(rect.minX, rect.width, visible.minX, visible.width, anchor?.x)
        }
        if axes.contains(.vertical) {
            offset.y = origin(rect.minY, rect.height, visible.minY, visible.height, anchor?.y)
        }
        return offset
    }

    package static func clampedContentOffset(
        _ offset: CGPoint,
        visibleSize: CGSize,
        contentSize: CGSize
    ) -> CGPoint {
        CGPoint(
            x: max(0, min(offset.x, contentSize.width - visibleSize.width)),
            y: max(0, min(offset.y, contentSize.height - visibleSize.height))
        )
    }
}

/// The scroll view around some content, for a reader placed inside it.
package struct ScrollAnchorViewportReference {
    package weak var value: (any ScrollAnchorViewport)?

    package init(_ value: (any ScrollAnchorViewport)? = nil) {
        self.value = value
    }
}

private struct ScrollAnchorRegistryKey: EnvironmentKey {
    static var defaultValue: ScrollAnchorRegistry? { nil }
}

private struct ScrollAnchorViewportKey: EnvironmentKey {
    static var defaultValue: ScrollAnchorViewportReference { .init() }
}

extension EnvironmentValues {
    package var scrollAnchorRegistry: ScrollAnchorRegistry? {
        get { self[ScrollAnchorRegistryKey.self] }
        set { self[ScrollAnchorRegistryKey.self] = newValue }
    }

    package var enclosingScrollViewport: ScrollAnchorViewportReference {
        get { self[ScrollAnchorViewportKey.self] }
        set { self[ScrollAnchorViewportKey.self] = newValue }
    }
}
