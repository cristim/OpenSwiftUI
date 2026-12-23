// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import OpenSwiftUI
import Testing

struct ViewModifierAdditionsTests {
    private struct Item: Identifiable {
        var id: Int
    }

    @Test @MainActor
    func modifiersAccept() {
        _ = Color.red.phaseAnimator([0, 1]) { content, phase in content.opacity(phase == 0 ? 1 : 0.5) }
        _ = Color.red.onContinuousHover { _ in }
        _ = Color.red.sheet(item: .constant(Item?.none)) { _ in Color.blue }
    }
}
#endif
