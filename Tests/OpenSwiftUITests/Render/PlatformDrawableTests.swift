// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@_spi(DisplayList_ViewSystem)
@testable import OpenSwiftUICore
import Testing

@MainActor
struct PlatformDrawableTests {
    @Test(arguments: [false, true])
    func appKitGetsTheDirectionOfTheContext(isFlipped: Bool) throws {
        let context = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        if isFlipped {
            context.translateBy(x: 0, y: 4)
            context.scaleBy(x: 1, y: -1)
        }
        var drawn: Bool?
        var content = PlatformDrawableContent()
        content.storage = .platformCallback { _ in drawn = NSGraphicsContext.current?.isFlipped }
        var state = PlatformDrawableContent.State()
        content.draw(in: context, size: CGSize(width: 4, height: 4), contentsScale: 1, state: &state)
        #expect(drawn == isFlipped)
    }
}
#endif
