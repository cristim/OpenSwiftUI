// Copyright (C) 2026 Darling contributors

#if canImport(CoreText)
import CoreText

@available(OpenSwiftUI_v7_0, *)
extension Font {
    /// A concrete font, which doesn't depend on an environment anymore.
    public struct Resolved: Hashable, @unchecked Sendable {
        let ctFont: CTFont

        /// The point size of the font.
        public var pointSize: CGFloat {
            // SwiftUI exports this type and `resolve(in:)` as members of an extension outside the module that
            // declares `Font`, which the compiler cannot produce here, where both are one module.
            @_silgen_name("$s7SwiftUI4FontVAAE8ResolvedV9pointSize12CoreGraphics7CGFloatVvg")
            get { CTFontGetSize(ctFont) }
        }
    }

    /// Evaluates the font for a context.
    ///
    /// Take the context from ``EnvironmentValues/fontResolutionContext``.
    ///
    /// - Parameter context: Information used to resolve the font.
    /// - Returns: The font that the context stands for.
    @_silgen_name("$s7SwiftUI4FontVAAE7resolve2inAcAE8ResolvedVAC7ContextV_tF")
    public func resolve(in context: Font.Context) -> Font.Resolved {
        Resolved(ctFont: platformFont(in: context))
    }
}

#if OPENSWIFTUI_DARLING
/// The metadata accessor of ``Font/Resolved``: the metadata, and 0 for the state of complete metadata.
@available(OpenSwiftUI_v7_0, *)
@_silgen_name("$s7SwiftUI4FontVAAE8ResolvedVMa")
public func _fontResolvedMetadata(_ request: Int) -> (UnsafeRawPointer, Int) {
    (unsafeBitCast(Font.Resolved.self as Any.Type, to: UnsafeRawPointer.self), 0)
}
#endif
#endif
