// Copyright (C) 2026 Lubos Dolezel

import Foundation
public import OpenSwiftUICore

@available(OpenSwiftUI_v1_0, *)
extension View {
    /// Makes this view react to a press as a button does: `action` runs when the press ends inside the view.
    ///
    /// - Parameter pressing: Called when the press starts or enters the view again, and when it ends or leaves.
    nonisolated public func _onButtonGesture(
        pressing: ((Bool) -> Void)? = nil,
        perform action: @escaping () -> Void
    ) -> some View {
        modifier(ButtonGestureModifier(pressing: pressing, action: action))
    }
}

private struct ButtonGestureModifier: ViewModifier {
    var pressing: ((Bool) -> Void)?
    var action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var area = Area()
    // Unlike the end of the gesture, this also sees that it was cancelled.
    @GestureState private var isInside = false

    private final class Area {
        var size = CGSize.zero

        func contains(_ location: CGPoint) -> Bool {
            CGRect(origin: .zero, size: size).contains(location)
        }
    }

    nonisolated init(pressing: ((Bool) -> Void)?, action: @escaping () -> Void) {
        self.pressing = pressing
        self.action = action
    }

    func body(content: Content) -> some View {
        content
            .background(GeometryReader { geometry in
                let _: Void = (area.size = geometry.size)
                Color.clear
            })
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isInside) { value, isInside, _ in
                        isInside = isEnabled && area.contains(value.location)
                    }
                    .onEnded { value in
                        if isEnabled, area.contains(value.location) {
                            action()
                        }
                    }
            )
            .modifier(PressReporter(isPressed: isInside, pressing: pressing))
    }
}

private struct PressReporter: ViewModifier {
    var isPressed: Bool
    var pressing: ((Bool) -> Void)?

    func body(content: Content) -> some View {
        if #available(OpenSwiftUI_v2_0, *) {
            content.onChange(of: isPressed) { pressing?($0) }
        } else {
            content
        }
    }
}
