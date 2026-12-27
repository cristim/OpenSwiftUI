//
//  SceneDefaultAppStorageTests.swift
//  OpenSwiftUITests
//
//  Copyright (C) 2026 Darling contributors

import Foundation
@testable import OpenSwiftUI
@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct SceneDefaultAppStorageTests {
    @Test
    func theSceneWritesTheStoreThatAppStorageReads() throws {
        let store = try #require(UserDefaults(suiteName: "SceneDefaultAppStorageTests"))
        let scene = _EmptyScene().defaultAppStorage(store)
        let content = try #require(scene as? ModifiedContent<_EmptyScene, _EnvironmentKeyWritingModifier<UserDefaults?>>)
        var environment = EnvironmentValues()
        #expect(environment.appStorageStore == nil)
        environment[keyPath: content.modifier.keyPath] = content.modifier.value
        #expect(environment.appStorageStore === store)
    }
}
