// Copyright (C) 2026 Darling contributors

#if os(macOS) && OPENSWIFTUI_DARLING
public import AppKit
public import OpenSwiftUICore

@available(OpenSwiftUI_v4_0, *)
extension ImageRenderer {
    /// The view as an AppKit image, or `nil` if the view has no size.
    ///
    /// The image has the size of the view in points. The renderer's scale
    /// decides how many pixels its bitmap has.
    public var nsImage: NSImage? {
        rasterize().map { NSImage(cgImage: $0.image, size: $0.size) }
    }
}
#endif
