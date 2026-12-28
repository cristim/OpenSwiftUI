//
//  PathTokenTests.swift
//  OpenSwiftUITests

import Foundation
@_spi(Private) import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct PathTokenTests {
    @Test
    func casesWithTheSameDataDiffer() {
        let data = Data([1, 2])
        #expect(PathToken.navigationPath(data: data) == .navigationPath(data: data))
        #expect(PathToken.navigationPath(data: data) != .navigationPath(data: Data([1])))
        #expect(PathToken.navigationPath(data: data) != .pathTokens([data]))
    }

    @Test
    func codingKeepsTheValue() throws {
        for token in [PathToken.navigationPath(data: Data([1, 2])), .pathTokens([Data(), Data([3])])] {
            let decoded = try JSONDecoder().decode(PathToken.self, from: JSONEncoder().encode(token))
            #expect(decoded == token)
        }
    }
}
