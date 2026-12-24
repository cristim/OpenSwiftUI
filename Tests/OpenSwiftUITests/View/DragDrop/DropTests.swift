// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
@testable import OpenSwiftUI
import Testing
import UniformTypeIdentifiers

struct DropTests {
    private struct Delegate: DropDelegate {
        func performDrop(info: DropInfo) -> Bool { true }
    }

    private final class SpyContainer: NSView, DropDestinationContainer {
        var registerCalls = 0
        var lastTypes: Set<String> = []

        override func registerForDraggedTypes(_ newTypes: [NSPasteboard.PasteboardType]) {
            registerCalls += 1
            lastTypes = Set(newTypes.map(\.rawValue))
        }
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

    @Test @MainActor
    func registersConcreteTypesAndSkipsUnchangedUpdates() {
        let container = SpyContainer()
        let target = DropTargetView()
        container.addSubview(target)

        target.setContentTypes([.fileURL])
        #expect(container.registerCalls == 1)
        #expect(container.lastTypes.contains(UTType.fileURL.identifier))
        #expect(container.lastTypes.contains("NSFilenamesPboardType"))

        target.setContentTypes([.fileURL])
        #expect(container.registerCalls == 1)

        target.setContentTypes([.image])
        #expect(container.registerCalls == 2)
        #expect(container.lastTypes.contains(UTType.image.identifier))
        #expect(container.lastTypes.contains(UTType.png.identifier))
        #expect(!container.lastTypes.contains("NSFilenamesPboardType"))
    }
}
#endif
