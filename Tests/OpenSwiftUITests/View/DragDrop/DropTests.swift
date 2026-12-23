// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import OpenSwiftUI
import Testing
import UniformTypeIdentifiers

struct DropTests {
    private struct Delegate: DropDelegate {
        func performDrop(info: DropInfo) -> Bool { true }
    }

    @Test
    func proposalKeepsItsOperation() {
        #expect(DropProposal(operation: .move).operation == .move)
    }

    @Test @MainActor
    func delegateDefaultsAndModifiers() {
        _ = Color.red.onDrop(of: [.fileURL], delegate: Delegate())
        _ = Color.red.onDrop(of: [.png], isTargeted: nil) { !$0.isEmpty }
    }
}
#endif
