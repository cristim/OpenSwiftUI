//
//  SymbolVariableValueModeTests.swift
//  OpenSwiftUICoreTests

import OpenSwiftUICore
import Testing

struct SymbolVariableValueModeTests {
    @Test
    func environmentKeepsTheModeThatWasSet() {
        guard #available(OpenSwiftUI_v7_0, *) else { return }
        var environment = EnvironmentValues()
        #expect(environment.symbolVariableValueMode == nil)

        environment.symbolVariableValueMode = .draw
        #expect(environment.symbolVariableValueMode == .draw)
        #expect(environment.symbolVariableValueMode != .color)
    }
}
