//
//  PrintingHostingView.swift
//  OpenSwiftUI

#if os(macOS)
public import AppKit
public import OpenSwiftUICore

/// An `NSHostingView` subclass used when printing SwiftUI content.
@available(OpenSwiftUI_v4_0, *)
@available(iOS, unavailable)
@available(tvOS, unavailable)
@available(watchOS, unavailable)
@available(visionOS, unavailable)
@preconcurrency
@MainActor
open class PrintingHostingView<Content: View>: NSHostingView<Content> {
    public required init(rootView: Content) {
        super.init(rootView: rootView)
    }

    @available(*, unavailable)
    public dynamic required init?(coder aDecoder: NSCoder) {
        preconditionFailure("init(coder:) has not been implemented")
    }
}
#endif
