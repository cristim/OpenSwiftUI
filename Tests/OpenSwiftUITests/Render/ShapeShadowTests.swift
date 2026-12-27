//
//  ShapeShadowTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.serialized, .tags(.aigc))
struct ShapeShadowTests {
    private static let gradient = LinearGradient(gradient: Gradient(colors: [.red, .blue.opacity(0.5)]), startPoint: .top, endPoint: .bottom)

    /// The shadows of the views in `content`.
    private func shadows(of content: some View) -> [NSShadow] {
        let host = NSHostingView(rootView: content.frame(width: 40, height: 40))
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        window.orderBack(nil)
        host.layoutSubtreeIfNeeded()
        func collect(_ view: NSView) -> [NSShadow] { (view.shadow.map { [$0] } ?? []) + view.subviews.flatMap(collect) }
        return collect(host)
    }

    @Test(arguments: [
        AnyView(Circle().fill(.red).shadow(color: .black, radius: 5, x: 1, y: 2)),
        AnyView(Ellipse().inset(by: 4).fill(.red.opacity(0.5)).shadow(color: .black, radius: 5, x: 1, y: 2)),
        AnyView(RoundedRectangle(cornerRadius: 8).fill(gradient).shadow(color: .black, radius: 5, x: 1, y: 2)),
        AnyView(Circle().stroke(.red, lineWidth: 2).shadow(color: .black, radius: 5, x: 1, y: 2)),
        AnyView(Circle().stroke(gradient, lineWidth: 2).shadow(color: .black, radius: 5, x: 1, y: 2)),
    ])
    func aShapeGivesItsShadowToItsView(content: AnyView) throws {
        let shadows = shadows(of: content)
        #expect(shadows.count == 1)
        let shadow = try #require(shadows.first)
        #expect(shadow.shadowBlurRadius == 5)
        #expect(shadow.shadowOffset == CGSize(width: 1, height: 2))
        // The layer applies the opacity of the paint.
        #expect(shadow.shadowColor?.alphaComponent == 1)
    }
}
#endif
