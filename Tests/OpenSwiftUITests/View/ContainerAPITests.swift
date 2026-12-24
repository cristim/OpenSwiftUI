// Copyright (C) 2026 Lubos Dolezel

import Foundation
import OpenSwiftUI
import Testing

private struct PassThroughTextFieldStyle: TextFieldStyle {}

@MainActor
struct ContainerAPITests {
    @Test
    func textContentTypeIsRecordedInTheEnvironment() {
        var values = EnvironmentValues()
        #expect(values.textContentType == nil)
        values.textContentType = "username"
        #expect(values.textContentType == "username")
    }

    @Test
    func anyShapeForwardsToTheWrappedShape() {
        let rect = CGRect(x: 1, y: 2, width: 30, height: 40)
        let erased = AnyShape(Rectangle())
        #expect(erased.path(in: rect).boundingRect == rect)
    }

    @Test
    func createBuildsTheSameForEachAsTheInitializers() {
        struct Item: Identifiable { let id: Int }
        let byIdentity = ForEach.create([Item(id: 1), Item(id: 2)]) { $0.id }
        let byKeyPath = ForEach.create(["a", "b"], id: \.self) { $0 }
        #expect(byIdentity.data.map(\.id) == [1, 2])
        #expect(byIdentity.content(Item(id: 3)) == 3)
        #expect(byKeyPath.content("c") == "c")
    }

    @Test
    func textFieldStyleDefaultsToTheUnchangedField() {
        #expect(PassThroughTextFieldStyle._Body.self == TextField<_TextFieldStyleLabel>.self)
    }
}
