// Copyright (C) 2026 Darling contributors
//
//  ColorHeadroomTests.swift
//  OpenSwiftUICoreTests

@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct ColorHeadroomTests {
    private let bright = Color(.sRGBLinear, red: 4, green: 2.5, blue: 0, opacity: 0.5)

    @Test(arguments: [nil, 0.5, 1, 4] as [Double?])
    func theHeadroomDoesNotChangeTheComponents(headroom: Double?) {
        let resolved = bright.headroom(headroom).resolve(in: EnvironmentValues())
        #expect(resolved.linearRed == 4)
        #expect(resolved.linearGreen == 2.5)
        #expect(resolved.linearBlue == 0)
        #expect(resolved.opacity == 0.5)
    }

    @Test
    func theHeadroomIsPartOfTheIdentity() {
        #expect(bright.headroom(4) == bright.headroom(4))
        #expect(bright.headroom(4).hashValue == bright.headroom(4).hashValue)
        #expect(bright.headroom(4) != bright.headroom(2))
        #expect(bright.headroom(4) != bright.headroom(nil))
        #expect(bright.headroom(4) != bright)
        #expect(bright.headroom(nil) != bright)
    }

    #if canImport(Darwin)
    @Test
    func thereIsNoConstantCoreGraphicsColor() {
        #expect(bright.cgColor != nil)
        #expect(bright.headroom(4).cgColor == nil)
        #expect(bright.headroom(nil).cgColor == nil)
    }
    #endif
}
