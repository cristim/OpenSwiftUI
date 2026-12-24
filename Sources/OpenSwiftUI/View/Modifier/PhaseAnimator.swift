// Copyright (C) 2026 Lubos Dolezel

@_spi(ForSwiftChartsOnly)
public import OpenSwiftUICore
import Dispatch

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Cycles through `phases`, animating from each to the next for as long as the view is shown.
    nonisolated public func phaseAnimator<Phase: Equatable, Phases: Sequence, Content: View>(
        _ phases: Phases,
        @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phase) -> Content,
        animation: @escaping (Phase) -> Animation? = { _ in .default }
    ) -> some View where Phases.Element == Phase {
        modifier(PhaseAnimatorModifier<Phase, Self, Content>(
            phases: Array(phases), content: content, animation: animation
        ))
    }
}

/// The least time a phase is shown, so that phases without an animation do not spin the main thread.
private let minimumPhaseDuration = 0.1

@available(OpenSwiftUI_v5_0, *)
private struct PhaseAnimatorModifier<Phase: Equatable, Base: View, Result: View>: ViewModifier {
    var phases: [Phase]
    var content: (PlaceholderContentView<Base>, Phase) -> Result
    var animation: (Phase) -> Animation?

    @State private var index = 0
    @State private var generation = 0

    func body(content base: Content) -> some View {
        base
            .modifier(PlaceholderContentView<Base>.withPlaceholderContent { placeholder in
                phaseContent(placeholder)
            })
            .onAppear {
                generation &+= 1
                advance(generation)
            }
            .onDisappear {
                generation &+= 1
            }
    }

    @ViewBuilder
    private func phaseContent(_ placeholder: PlaceholderContentView<Base>) -> some View {
        if phases.isEmpty {
            placeholder
        } else {
            content(placeholder, phases[index % phases.count])
        }
    }

    private func advance(_ expected: Int) {
        guard phases.count > 1 else { return }
        DispatchQueue.main.async {
            guard generation == expected else { return }
            let next = (index + 1) % phases.count
            let start = DispatchTime.now()
            withAnimation(animation(phases[next])) {
                index = next
            } completion: {
                DispatchQueue.main.asyncAfter(deadline: start + minimumPhaseDuration) {
                    advance(expected)
                }
            }
        }
    }
}
