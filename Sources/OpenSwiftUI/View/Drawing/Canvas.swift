// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
public import OpenSwiftUICore

/// A view that draws into a canvas at its current layout size.
@available(OpenSwiftUI_v3_0, *)
nonisolated public struct Canvas<Symbols: View>: View {
    public var renderer: (inout GraphicsContext, CGSize) -> Void
    public var isOpaque: Bool
    public var colorMode: ColorRenderingMode
    public var rendersAsynchronously: Bool

    @MainActor
    public var body: some View {
        CanvasSurface(
            renderer: renderer,
            isOpaque: isOpaque,
            colorMode: colorMode,
            rendersAsynchronously: rendersAsynchronously
        )
        .frame(idealWidth: 10, maxWidth: .infinity, idealHeight: 10, maxHeight: .infinity)
    }
}

@available(OpenSwiftUI_v3_0, *)
extension Canvas where Symbols == EmptyView {
    /// Creates a canvas that draws using a graphics context.
    nonisolated public init(
        opaque: Bool = false,
        colorMode: ColorRenderingMode = .nonLinear,
        rendersAsynchronously: Bool = false,
        renderer: @escaping (inout GraphicsContext, CGSize) -> Void
    ) {
        self.renderer = renderer
        isOpaque = opaque
        self.colorMode = colorMode
        self.rendersAsynchronously = rendersAsynchronously
    }
}

@available(OpenSwiftUI_v3_0, *)
private struct CanvasSurface: NSViewRepresentable {
    var renderer: (inout GraphicsContext, CGSize) -> Void
    var isOpaque: Bool
    var colorMode: ColorRenderingMode
    var rendersAsynchronously: Bool

    func makeNSView(context: Context) -> SurfaceView {
        SurfaceView()
    }

    func updateNSView(_ view: SurfaceView, context: Context) {
        view.configuration = Configuration(
            renderer: renderer, environment: context.environment, isOpaque: isOpaque, colorMode: colorMode
        )
        view.wantsLayer = rendersAsynchronously
        view.layer?.drawsAsynchronously = rendersAsynchronously
        view.needsDisplay = true
    }

    struct Configuration {
        var renderer: (inout GraphicsContext, CGSize) -> Void
        var environment: EnvironmentValues
        var isOpaque: Bool
        var colorMode: ColorRenderingMode
    }

    final class SurfaceView: NSView {
        var configuration: Configuration?

        override var isFlipped: Bool { true }
        override var isOpaque: Bool {
            get { configuration?.isOpaque ?? false }
            set { configuration?.isOpaque = newValue }
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            guard let configuration, let destination = NSGraphicsContext.current?.cgContext,
                  bounds.width > 0, bounds.height > 0 else { return }
            let scale = window?.backingScaleFactor ?? 1

            if let (bitmap, height) = makeBitmap(mode: configuration.colorMode, scale: scale) {
                bitmap.translateBy(x: 0, y: CGFloat(height))
                bitmap.scaleBy(x: scale, y: -scale)
                render(configuration, in: bitmap, scale: scale)
                if let image = bitmap.makeImage() {
                    destination.saveGState()
                    destination.translateBy(x: bounds.minX, y: bounds.maxY)
                    destination.scaleBy(x: 1, y: -1)
                    destination.draw(image, in: CGRect(origin: .zero, size: bounds.size))
                    destination.restoreGState()
                    return
                }
            }

            render(configuration, in: destination, scale: scale)
        }

        private func render(_ configuration: Configuration, in context: CGContext, scale: CGFloat) {
            let size = bounds.size
            GraphicsContext.renderingTo(cgContext: context, environment: configuration.environment, deviceScale: scale) {
                configuration.renderer(&$0, size)
            }
        }

        private func makeBitmap(mode: ColorRenderingMode, scale: CGFloat) -> (CGContext, Int)? {
            guard mode != .nonLinear,
                  let width = Int(exactly: (bounds.width * scale).rounded(.up)),
                  let height = Int(exactly: (bounds.height * scale).rounded(.up)),
                  width > 0, height > 0 else { return nil }

            let extended = mode == .extendedLinear
            guard let colorSpace = CGColorSpace(name: extended ? CGColorSpace.extendedLinearSRGB : CGColorSpace.linearSRGB)
            else { return nil }
            let bitsPerComponent = extended ? 16 : 8
            let alpha = CGImageAlphaInfo.premultipliedLast.rawValue
            #if OPENSWIFTUI_DARLING
            let format = alpha | (extended ? CGBitmapInfo.floatComponents.rawValue : 0)
            let context = CGBitmapContextCreate(
                nil, width, height, bitsPerComponent, 0, colorSpace, CGBitmapInfo(rawValue: format)
            )?.takeRetainedValue()
            #else
            let format = alpha | (extended ? CGBitmapInfo.floatComponents.rawValue : 0)
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: bitsPerComponent,
                bytesPerRow: 0, space: colorSpace, bitmapInfo: format
            )
            #endif
            guard let context else { return nil }
            return (context, height)
        }
    }
}
#endif
