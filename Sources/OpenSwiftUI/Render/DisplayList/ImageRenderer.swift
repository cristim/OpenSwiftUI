// Copyright (C) 2026 Lubos Dolezel

#if os(macOS) && OPENSWIFTUI_DARLING
import CoreFoundation
public import CoreGraphics
@_spi(ForOpenSwiftUIOnly)
public import OpenSwiftUICore
#if OPENSWIFTUI_OPENCOMBINE
public import OpenCombine
#else
public import Combine
#endif

/// Renders the layout and drawing primitives of a SwiftUI view to Core Graphics.
@available(OpenSwiftUI_v4_0, *)
@MainActor
public final class ImageRenderer<Content: View>: ObservableObject {
    public let objectWillChange = ObservableObjectPublisher()

    public var content: Content {
        willSet { objectWillChange.send() }
        didSet { rootNeedsUpdate = true }
    }

    public var proposedSize: ProposedViewSize = .unspecified {
        willSet { objectWillChange.send() }
    }

    public var scale: CGFloat = 1 {
        willSet { objectWillChange.send() }
    }

    public var isOpaque = false {
        willSet { objectWillChange.send() }
    }

    public var colorMode: ColorRenderingMode = .nonLinear {
        willSet { objectWillChange.send() }
    }

    private let graph: ViewGraph
    private var displayScale: CGFloat?
    private var rootNeedsUpdate = true
    private var evaluatingGraph = false

    public init(content: Content) {
        self.content = content
        graph = Update.perform {
            ViewGraph(rootViewType: Content.self, requestedOutputs: [.displayList, .layout])
        }
    }

    public var cgImage: CGImage? {
        rasterize()?.image
    }

    /// The bitmap of the view at the renderer's scale, and the size of the view in points.
    func rasterize() -> (image: CGImage, size: CGSize)? {
        guard let (size, list) = snapshot(scale: scale),
              let width = Int(exactly: (size.width * scale).rounded(.up)),
              let height = Int(exactly: (size.height * scale).rounded(.up)),
              let context = makeBitmap(width: width, height: height) else { return nil }

        if isOpaque {
            CGContextSetRGBFillColor(context, 0, 0, 0, 1)
            CGContextFillRect(context, CGRect(x: 0, y: 0, width: width, height: height))
        }
        // Anchor the point-space top edge to the top of the integral pixel buffer.
        context.translateBy(x: 0, y: CGFloat(height) - size.height * scale)
        context.scaleBy(x: scale, y: scale)
        list.drawOffscreen(in: context, size: size, scale: scale)
        return context.makeImage().map { ($0, size) }
    }

    /// Measures the view and supplies a drawing function for an arbitrary Core Graphics context.
    public func render(
        rasterizationScale: CGFloat = 1,
        renderer: (CGSize, (CGContext) -> Void) -> Void
    ) {
        guard let (size, list) = snapshot(scale: rasterizationScale) else { return }
        renderer(size) { context in
            list.drawOffscreen(in: context, size: size, scale: rasterizationScale)
        }
    }

    private func snapshot(scale: CGFloat) -> (CGSize, DisplayList)? {
        guard !evaluatingGraph, scale.isFinite, scale > 0 else { return nil }
        evaluatingGraph = true
        defer { evaluatingGraph = false }
        return Update.perform {
            if rootNeedsUpdate {
                graph.setRootView(content)
                rootNeedsUpdate = false
            }
            if displayScale != scale {
                var environment = EnvironmentValues()
                environment.configureForRoot()
                environment.displayScale = scale
                graph.setEnvironment(environment)
                displayScale = scale
            }
            graph.flushTransactions()
            graph.instantiateIfNeeded()
            let size = graph.sizeThatFits(_ProposedSize(proposedSize))
            guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }

            graph.setProposedSize(size)
            graph.setContainerSize(.fixed(size))
            graph.updateOutputs(at: .zero)
            return (size, graph.displayList().0)
        }
    }

    private func makeBitmap(width: Int, height: Int) -> CGContext? {
        guard width > 0, height > 0 else { return nil }
        let space: CFString
        let bitsPerComponent: Int
        switch colorMode {
        case .nonLinear:
            space = CGColorSpace.sRGB
            bitsPerComponent = 8
        case .linear:
            space = CGColorSpace.linearSRGB
            bitsPerComponent = 8
        case .extendedLinear:
            space = CGColorSpace.extendedLinearSRGB
            bitsPerComponent = 16
        }
        let (pixelCount, pixelOverflow) = width.multipliedReportingOverflow(by: height)
        let bytesPerPixel = bitsPerComponent / 2
        guard !pixelOverflow, pixelCount <= Int.max / bytesPerPixel,
              let colorSpace = CGColorSpace(name: space) else { return nil }
        let alpha = isOpaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast
        let flags = alpha.rawValue | (bitsPerComponent == 16 ? CGBitmapInfo.floatComponents.rawValue : 0)
        return CGBitmapContextCreate(nil, width, height, bitsPerComponent, 0, colorSpace, CGBitmapInfo(rawValue: flags))?.takeRetainedValue()
    }
}
#endif
