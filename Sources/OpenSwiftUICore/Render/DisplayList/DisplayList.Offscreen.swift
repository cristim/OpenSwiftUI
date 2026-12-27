// Copyright (C) 2026 Lubos Dolezel

#if os(macOS) && OPENSWIFTUI_DARLING
package import CoreGraphics
import OpenSwiftUI_SPI

extension DisplayList {
    /// Draws the display list's Core Graphics content without instantiating platform views.
    package func drawOffscreen(in context: CGContext, size: CGSize, scale: CGFloat) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        CGContextClipToRect(context, CGRect(origin: .zero, size: size))
        let renderer = OffscreenDisplayListRenderer(context: context, scale: scale)
        renderer.draw(self)
    }
}

private struct OffscreenDisplayListRenderer {
    let context: CGContext
    let scale: CGFloat

    func draw(_ list: DisplayList) {
        for item in list.items {
            context.saveGState()
            context.translateBy(x: item.position.x, y: item.position.y)
            let bounds = CGRect(origin: .zero, size: item.size)
            switch item.value {
            case .empty, .states:
                break
            case let .content(content):
                draw(content.value, in: bounds)
            case let .effect(effect, children):
                draw(effect, children: children, in: bounds)
            }
            context.restoreGState()
        }
    }

    private func draw(_ content: DisplayList.Content.Value, in bounds: CGRect) {
        switch content {
        case let .color(color), let .chameleonColor(color, _):
            fill(color, in: bounds)
        case let .shape(path, paint, style):
            if let color = paint.as(type: Color.Resolved.self) {
                CGContextSetShouldAntialias(context, style.isAntialiased)
                CGContextSetFillColorWithColor(context, color.cgColor)
                context.addPath(path.cgPath)
                context.fillPath(using: style.isEOFilled ? .evenOdd : .winding)
            } else if let gradient = paint.resolvedGradient {
                GradientPaint(gradient).draw(in: context, path: path.cgPath, bounds: bounds, style: style)
            } else if let image = paint.as(type: ImageResolvedPaint.self) {
                image.draw(in: context, path: path.cgPath, bounds: bounds, style: style)
            }
        case let .image(image):
            draw(image, in: bounds)
        case let .text(text, textSize):
            var drawable = PlatformDrawableContent()
            drawable.storage = .platformCallback { size in
                text.text.draw(
                    in: CGRect(origin: .zero, size: size),
                    with: textSize,
                    applyingMarginOffsets: true,
                    containsResolvable: text.text.isDynamic,
                    context: .shared,
                    renderer: text.renderer
                )
            }
            var state = PlatformDrawableContent.State()
            drawable.draw(in: context, size: bounds.size, contentsScale: scale, state: &state)
        case let .flattened(list, offset, _):
            context.translateBy(x: -offset.x, y: -offset.y)
            draw(list)
        case .platformView, .platformLayer, .view, .placeholder, .drawing:
            drawPlaceholder(in: bounds)
        case .backdrop, .shadow:
            break
        }
    }

    private func draw(_ effect: DisplayList.Effect, children: DisplayList, in bounds: CGRect) {
        switch effect {
        case let .opacity(alpha):
            CGContextSetAlpha(context, CGFloat(alpha))
            CGContextBeginTransparencyLayer(context, nil)
            draw(children)
            CGContextEndTransparencyLayer(context)
        case .compositingGroup:
            CGContextBeginTransparencyLayer(context, nil)
            draw(children)
            CGContextEndTransparencyLayer(context)
        case let .clip(path, style, options):
            guard !options.contains(.inverse) else {
                draw(children)
                return
            }
            CGContextSetShouldAntialias(context, style.isAntialiased)
            context.addPath(path.cgPath)
            if style.isEOFilled {
                CGContextEOClip(context)
            } else {
                CGContextClip(context)
            }
            draw(children)
        case let .mask(mask, options):
            guard !options.contains(.inverse), let (image, frame) = render(mask) else {
                draw(children)
                return
            }
            // The image of the mask is upright, and an image is drawn upwards.
            context.translateBy(x: 0, y: frame.minY + frame.maxY)
            context.scaleBy(x: 1, y: -1)
            CGContextClipToMask(context, frame, image)
            context.scaleBy(x: 1, y: -1)
            context.translateBy(x: 0, y: -frame.minY - frame.maxY)
            draw(children)
        case let .transform(transform):
            if let affine = transform.affineTransform {
                context.concatenate(affine)
            }
            draw(children)
        case .platformGroup:
            drawPlaceholder(in: bounds)
        default:
            draw(children)
        }
    }

    /// Draws a mask into an image that covers the visible part of the context.
    private func render(_ mask: DisplayList) -> (CGImage, CGRect)? {
        let visible = CGContextGetClipBoundingBox(context).integral
        let width = Int((visible.width * scale).rounded(.up))
        let height = Int((visible.height * scale).rounded(.up))
        guard width > 0, height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let bitmap = _CGBitmapContextCreate(width, height, space, CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let frame = CGRect(
            origin: visible.origin,
            size: CGSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale)
        )
        bitmap.translateBy(x: 0, y: CGFloat(height))
        bitmap.scaleBy(x: scale, y: -scale)
        bitmap.translateBy(x: -frame.minX, y: -frame.minY)
        OffscreenDisplayListRenderer(context: bitmap, scale: scale).draw(mask)
        return bitmap.makeImage().map { ($0, frame) }
    }

    private func fill(_ color: Color.Resolved, in bounds: CGRect) {
        CGContextSetFillColorWithColor(context, color.cgColor)
        CGContextFillRect(context, bounds)
    }

    private func draw(_ image: GraphicsImage, in bounds: CGRect) {
        switch image.contents {
        case let .cgImage(bitmap):
            let (transform, dimensions) = image.orientation.drawing(in: bounds.size)
            context.concatenate(transform)
            context.translateBy(x: 0, y: dimensions.height)
            context.scaleBy(x: 1, y: -1)
            let frame = CGRect(origin: .zero, size: dimensions)
            if let maskColor = image.maskColor {
                CGContextClipToMask(context, frame, bitmap)
                fill(maskColor, in: frame)
            } else {
                context.draw(bitmap, in: frame)
            }
        case let .color(color):
            fill(color, in: bounds)
        case .none:
            break
        default:
            drawPlaceholder(in: bounds)
        }
    }

    private func drawPlaceholder(in bounds: CGRect) {
        CGContextSetRGBFillColor(context, 0.6, 0.6, 0.6, 0.2)
        CGContextFillRect(context, bounds)
    }
}
#endif
