// Copyright (C) 2026 Lubos Dolezel

public import OpenSwiftUICore

extension ShapeStyle where Self == FillShapeStyle {
    /// An overlay fill style for shapes on an existing background.
    @available(OpenSwiftUI_v5_0, *)
    @_alwaysEmitIntoClient
    public static var fill: FillShapeStyle { .init() }
}

/// An overlay fill that uses the system colors for four levels of emphasis.
@available(OpenSwiftUI_v5_0, *)
@frozen
public struct FillShapeStyle: ShapeStyle {
    public init() {}

    public func _apply(to shape: inout _ShapeStyle_Shape) {
        switch shape.operation {
        case let .prepareText(level):
            shape.result = .preparedText(.foregroundColor(Self.color(at: level)))
        case let .resolveStyle(name, levels):
            for level in levels {
                let color = Self.color(at: level).resolve(in: shape.environment)
                shape.stylePack[name, level] = .init(.color(color))
            }
        case let .fallbackColor(level):
            shape.result = .color(Self.color(at: level))
        case .copyStyle, .primaryStyle:
            shape.result = .style(AnyShapeStyle(self))
        case .multiLevel:
            shape.result = .bool(true)
        case .modifyBackground:
            break
        }
    }

    private static func color(at level: Int) -> Color {
        switch level {
        case ...0: .primarySystemFill
        case 1: .secondarySystemFill
        case 2: .tertiarySystemFill
        default: .quaternarySystemFill
        }
    }
}
