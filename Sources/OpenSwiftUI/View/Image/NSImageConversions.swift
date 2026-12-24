//
//  NSImageConversions.swift
//  OpenSwiftUI
//
//  Audited for 6.5.4
//  Status: Complete

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
public import OpenSwiftUICore
import OpenRenderBoxShims

// MARK: - Image + NSImage

@available(OpenSwiftUI_v1_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
extension Image {

    /// Creates a OpenSwiftUI image from an AppKit image instance.
    /// - Parameter nsImage: The AppKit image to wrap with a OpenSwiftUI ``Image``.
    /// instance.
    public init(nsImage: NSImage) {
        self.init(nsImage)
    }
}

// MARK: - NSImage + ImageProvider

extension NSImage: ImageProvider {

    package func resolve(in context: ImageResolutionContext) -> Image.Resolved {
        let displayScale = context.environment.displayScale
        let layer = VectorImageLayer(nsImage: self, scale: displayScale)
        let isTemplate = context.environment.imageIsTemplate(renderingMode: isTemplate ? .template : nil)
        var graphicsImage = GraphicsImage(
            contents: .vectorLayer(layer),
            scale: displayScale,
            unrotatedPixelSize: size * displayScale,
            orientation: .up,
            isTemplate: isTemplate,
            resizingInfo: nil
        )
        graphicsImage.allowedDynamicRange = context.effectiveAllowedDynamicRange(for: graphicsImage)
        if context.environment.shouldRedactContent {
            graphicsImage.redact(in: context.environment)
        }
        let label = AccessibilityImageLabel(resolvedAccessibilityDescription)
        return Image.Resolved(
            image: graphicsImage,
            decorative: false,
            label: label,
            basePlatformItemImage: self
        )
    }

    package var resolvedAccessibilityDescription: String? {
        guard let description = accessibilityDescription, !description.isEmpty else {
            return nil
        }
        return description
    }

    package func resolveNamedImage(in context: ImageResolutionContext) -> Image.NamedResolved? {
        nil
    }
}

#if !OPENSWIFTUI_LINK_COREUI
#if OPENSWIFTUI_DARLING
private typealias PlatformSymbolConfiguration = NSImageSymbolConfiguration
private typealias PlatformSymbolScale = NSImageSymbolScale
#else
@available(macOS 11.0, *)
private typealias PlatformSymbolConfiguration = NSImage.SymbolConfiguration
@available(macOS 11.0, *)
private typealias PlatformSymbolScale = NSImage.SymbolScale
#endif

struct AppKitNamedImageFallbackProvider: NamedImageFallbackProvider {
    func resolve(
        provider: Image.NamedImageProvider,
        pointSize: CGFloat,
        weight: CGFloat,
        in context: ImageResolutionContext
    ) -> Image.Resolved? {
        let image: NSImage?
        switch provider.location {
        case .system, .privateSystem:
            if #available(macOS 11.0, *), !provider.name.isEmpty {
                let symbol: NSImage?
                if let value = provider.value, #available(macOS 13.0, *) {
                    symbol = NSImage(
                        systemSymbolName: provider.name,
                        variableValue: Double(value),
                        accessibilityDescription: nil
                    )
                } else {
                    symbol = NSImage(systemSymbolName: provider.name, accessibilityDescription: nil)
                }
                guard let symbol else {
                    return nil
                }
                let configuration = PlatformSymbolConfiguration(
                    pointSize: pointSize,
                    weight: NSFont.Weight(rawValue: weight),
                    scale: context.environment.imageScale.nsSymbolScale
                )
                image = symbol.withSymbolConfiguration(configuration) ?? symbol
            } else {
                image = nil
            }
        case let .bundle(bundle):
            image = bundle.image(forResource: provider.name)
        }
        guard let image else {
            return nil
        }
        var resolved = image.resolve(in: context)
        resolved.decorative = provider.decorative
        if let label = provider.label {
            resolved.label = label
        }
        return resolved
    }
}

@available(macOS 11.0, *)
extension Image.Scale {
    fileprivate var nsSymbolScale: PlatformSymbolScale {
        switch self {
        case .small:
            return .small
        case .medium:
            return .medium
        case .large:
            return .large
        default:
            return .medium
        }
    }
}
#endif
#endif
