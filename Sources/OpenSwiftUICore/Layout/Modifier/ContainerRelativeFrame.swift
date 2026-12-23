// Copyright (C) 2026 Lubos Dolezel

public import Foundation
import OpenAttributeGraphShims

@available(OpenSwiftUI_v5_0, *)
extension View {
    /// Gives this view a frame with the size of the nearest container, such as a window or a scroll view.
    nonisolated public func containerRelativeFrame(
        _ axes: Axis.Set,
        alignment: Alignment = .center
    ) -> some View {
        containerRelativeFrame(axes, alignment: alignment) { length, _ in length }
    }

    /// Gives this view a frame of `span` out of `count` equal parts of the nearest container.
    nonisolated public func containerRelativeFrame(
        _ axes: Axis.Set,
        count: Int,
        span: Int = 1,
        spacing: CGFloat,
        alignment: Alignment = .center
    ) -> some View {
        containerRelativeFrame(axes, alignment: alignment) { length, _ in
            // A container without room for the spacing, such as one that has no size yet, has empty parts.
            let part = max(0, length - spacing * CGFloat(count - 1)) / CGFloat(count)
            return part * CGFloat(span) + spacing * CGFloat(span - 1)
        }
    }

    /// Gives this view a frame with lengths computed from those of the nearest container.
    nonisolated public func containerRelativeFrame(
        _ axes: Axis.Set,
        alignment: Alignment = .center,
        _ length: @escaping (CGFloat, Axis) -> CGFloat
    ) -> some View {
        modifier(ContainerRelativeFrameModifier(axes: axes, alignment: alignment, length: length))
    }
}

private struct ContainerRelativeFrameModifier: MultiViewModifier, PrimitiveViewModifier {
    var axes: Axis.Set
    var alignment: Alignment
    var length: (CGFloat, Axis) -> CGFloat

    nonisolated static func _makeView(
        modifier: _GraphValue<Self>,
        inputs: _ViewInputs,
        body: @escaping (_Graph, _ViewInputs) -> _ViewOutputs
    ) -> _ViewOutputs {
        let frame = Attribute(ContainerRelativeFrame(modifier: modifier.value, containerSize: inputs.containerSize))
        return _FrameLayout._makeView(modifier: _GraphValue(frame), inputs: inputs, body: body)
    }
}

private struct ContainerRelativeFrame: Rule {
    @Attribute var modifier: ContainerRelativeFrameModifier
    @OptionalAttribute var containerSize: ViewSize?

    var value: _FrameLayout {
        func length(_ axis: Axis) -> CGFloat? {
            guard let containerSize, modifier.axes.contains(Axis.Set(axis)) else { return nil }
            return modifier.length(containerSize[axis], axis)
        }
        return _FrameLayout(
            width: length(.horizontal),
            height: length(.vertical),
            alignment: modifier.alignment
        )
    }
}
