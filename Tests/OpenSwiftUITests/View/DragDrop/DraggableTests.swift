// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import OpenSwiftUI
import Testing

struct DraggableTests {
    @Test @MainActor
    func modifierAcceptsAString() {
        _ = Color.red.draggable("text") { Color.blue }
    }
}
#endif
