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
}

/// Weak references to a dynamic layout container whose children may be scroll targets.
package struct ScrollAnchorContainer {
    var info: WeakAttribute<DynamicContainer.Info>
    var geometries: WeakAttribute<[ViewGeometry]>
    var transform: WeakAttribute<ViewTransform>
    var environment: WeakAttribute<EnvironmentValues>
    var lazy: Lazy?

    struct Lazy {
        var state: WeakAttribute<LazyContainerState>
        var position: WeakAttribute<ViewOrigin>
        var size: WeakAttribute<ViewSize>
        var phase: WeakAttribute<ViewPhase>
    }
}

extension ViewGraph {
    package func registerScrollAnchorContainer(
        info: Attribute<DynamicContainer.Info>,
        geometries: Attribute<[ViewGeometry]>,
        transform: Attribute<ViewTransform>,
        environment: Attribute<EnvironmentValues>,
        lazy: (state: Attribute<LazyContainerState>, position: Attribute<ViewOrigin>, size: Attribute<ViewSize>, phase: Attribute<ViewPhase>)? = nil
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
            environment: WeakAttribute(environment),
            lazy: lazy.map { lazy in
                .init(
                    state: WeakAttribute(lazy.state),
                    position: WeakAttribute(lazy.position),
                    size: WeakAttribute(lazy.size),
                    phase: WeakAttribute(lazy.phase)
                )
            }
        ))
    }

    package var hasLazyContainers: Bool {
        scrollAnchorContainers.contains { $0.lazy?.state.attribute != nil }
    }

    /// Makes the lazy containers in this graph have the children in `visible`, a part of the scrolled content.
    /// Returns whether any was missing, which takes another layout.
    @MainActor
    package func updateLazyContainers(visible: CGRect) -> Bool {
        Update.ensure {
            var placements: [LazyContainerState.Placement] = []
            for container in scrollAnchorContainers {
                guard let lazy = container.lazy,
                      let state = lazy.state.attribute?.value,
                      // Placing the children measures the lines.
                      container.geometries.attribute?.value != nil,
                      let position = lazy.position.attribute?.value,
                      let size = lazy.size.attribute?.value,
                      let transform = container.transform.attribute?.value
                else { continue }
                let frame = contentRect(CGRect(origin: .zero, size: size.value), at: position, transform: transform)
                placements.append(.init(
                    state: state,
                    visible: state.isVertical
                        ? visible.minY - frame.minY ..< visible.maxY - frame.minY
                        : visible.minX - frame.minX ..< visible.maxX - frame.minX,
                    length: state.isVertical ? frame.height : frame.width,
                    isBeingRemoved: lazy.phase.attribute?.value.isBeingRemoved == true
                ))
            }
            return LazyContainerState.update(placements)
        }
    }

    /// A rectangle in the coordinates of a view at `position`, in those of the hosted content.
    fileprivate func contentRect(_ rect: CGRect, at position: ViewOrigin, transform: ViewTransform) -> CGRect {
        var rect = rect
        rect.convert(to: .global, transform: transform.withPosition(position))
        // Both points come from the same root transform, so the host's place in the window cancels out.
        let root = self.transform.convert(.localToSpace(.global), point: .zero)
        return rect.offsetBy(dx: -root.x, dy: -root.y)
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

/// The scroll views and identified views reachable from one `ScrollViewReader`, or from a modifier
/// that follows the first scroll view below it.
package final class ScrollAnchorRegistry {
    private struct Viewport {
        weak var value: (any ScrollAnchorViewport)?
    }

    private struct Request {
        var isRetry = false
        let perform: @MainActor (any ScrollAnchorViewport) -> Outcome
    }

    private enum Outcome {
        case missing
        /// The view will exist after the next layout.
        case pending
        case done
    }

    /// The registry of an enclosing reader, which also reaches everything registered here.
    package weak var parent: ScrollAnchorRegistry?
    /// The graph of the reader. Its pending update may create the scroll view.
    package weak var readerGraph: ViewGraph?
    /// Called with the geometry of the first scroll view, after its layout and when it scrolls.
    package var onGeometryChange: ((ScrollGeometry) -> Void)?
    /// Called when the user has scrolled the first scroll view.
    package var onUserScroll: (() -> Void)?
    private var viewports: [Viewport] = []
    private var requests: [Request] = []

    package init() {}

    /// Adds a scroll view below the reader, also to the enclosing readers.
    @MainActor
    package func add(_ viewport: any ScrollAnchorViewport) {
        append(viewport)
        parent?.add(viewport)
    }

    /// Adds the scroll view around the reader. It is not below what is between the two.
    @MainActor
    package func addEnclosing(_ viewport: any ScrollAnchorViewport) {
        append(viewport)
    }

    private func append(_ viewport: any ScrollAnchorViewport) {
        viewports.removeAll { $0.value == nil }
        guard !viewports.contains(where: { $0.value === viewport }) else { return }
        if onGeometryChange != nil, !viewports.isEmpty {
            Log.runtimeIssues("Only the first scroll view below onScrollGeometryChange invokes its action.")
        }
        viewports.append(Viewport(value: viewport))
    }

    package func geometryDidChange(_ geometry: ScrollGeometry, of viewport: any ScrollAnchorViewport) {
        forEachRegistry(following: viewport) { $0.onGeometryChange?(geometry) }
    }

    package func userDidScroll(_ viewport: any ScrollAnchorViewport) {
        forEachRegistry(following: viewport) { $0.onUserScroll?() }
    }

    /// Visits this registry and the enclosing ones whose first scroll view is `viewport`.
    private func forEachRegistry(
        following viewport: any ScrollAnchorViewport,
        _ body: (ScrollAnchorRegistry) -> Void
    ) {
        var current: ScrollAnchorRegistry? = self
        while let registry = current {
            if registry.viewports.first(where: { $0.value != nil })?.value === viewport {
                body(registry)
            }
            current = registry.parent
        }
    }

    /// Scrolls the first scroll view whose content has a view identified by `id`.
    package func scroll<ID>(toID id: ID, anchor: UnitPoint?) where ID: Hashable {
        enqueue { viewport in
            guard let rect = self.frame(of: id, in: viewport.anchorGraph) else {
                return self.requestLazyView(id: id, in: viewport.anchorGraph) ? .pending : .missing
            }
            viewport.scroll(to: rect, anchor: anchor)
            return .done
        }
    }

    package func scroll(toRect rect: CGRect, anchor: UnitPoint?) {
        enqueue { viewport in
            viewport.scroll(to: rect, anchor: anchor)
            return .done
        }
    }

    package func scroll(toContentOffset offset: CGPoint) {
        enqueue { viewport in
            viewport.scroll(toContentOffset: offset)
            return .done
        }
    }

    // The target may only exist after the pending update, for example a row appended
    // by the same action, so requests wait for the next layout.
    private func enqueue(_ perform: @escaping @MainActor (any ScrollAnchorViewport) -> Outcome) {
        if requests.isEmpty {
            scheduleResolve()
        }
        requests.append(Request(perform: perform))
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
                var outcome = Outcome.missing
                for viewport in targets where outcome == .missing {
                    outcome = request.perform(viewport)
                }
                // One more turn for a view which the layout above did not create yet.
                if outcome != .done, !request.isRetry {
                    retries.append(Request(isRetry: true, perform: request.perform))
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

    /// Makes a lazy container create the view identified by `id`, if one has it.
    private func requestLazyView<ID>(id: ID, in graph: ViewGraph) -> Bool where ID: Hashable {
        graph.scrollAnchorContainers.contains { container in
            guard let registry = container.environment.attribute?.value.scrollAnchorRegistry,
                  registry.isDescendant(of: self)
            else { return false }
            return container.lazy?.state.attribute?.value.request(childWithID: id) ?? false
        }
    }

    /// The frame, in the hosted content's coordinates, of the view identified by `id`.
    private func frame<ID>(of id: ID, in graph: ViewGraph) -> CGRect? where ID: Hashable {
        for container in graph.scrollAnchorContainers {
            guard let containerRegistry = container.environment.attribute?.value.scrollAnchorRegistry,
                  containerRegistry.isDescendant(of: self),
                  let info = container.info.attribute?.value,
                  let geometries = container.geometries.attribute?.value,
                  let transform = container.transform.attribute?.value
            else { continue }
            let activeCount = info.items.count - info.unusedCount - info.removedCount
            for item in info.items.prefix(activeCount) {
                guard item.id?.containsID(id) == true else { continue }
                var frame = CGRect.null
                for index in Int(item.precedingViewCount) ..< Int(item.count) where index < geometries.count {
                    let geometry = geometries[index]
                    let rect = CGRect(origin: .zero, size: geometry.dimensions.size.value)
                    frame = frame.union(graph.contentRect(rect, at: geometry.origin, transform: transform))
                }
                guard !frame.isNull else { continue }
                return frame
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
