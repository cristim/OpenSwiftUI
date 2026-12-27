//
//  MaterialTests.swift
//  OpenSwiftUICoreTests

@testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct MaterialTests {
    private func fill(_ style: some ShapeStyle, in environment: EnvironmentValues) -> ShapeStyle.Pack.Fill {
        var shape = _ShapeStyle_Shape(
            operation: .resolveStyle(name: .foreground, levels: 0 ..< 1),
            environment: environment
        )
        style._apply(to: &shape)
        return shape.stylePack[.foreground, 0].fill
    }

    private var onMaterial: EnvironmentValues {
        var environment = EnvironmentValues()
        environment.backgroundMaterial = .regular
        return environment
    }

    @Test(arguments: [HierarchicalShapeStyle.primary, .secondary, .tertiary, .quaternary, .quinary])
    func hierarchicalStyleOnMaterialHasItsPlainColor(_ style: HierarchicalShapeStyle) {
        let resolved = fill(style, in: onMaterial)
        #expect(resolved == fill(style, in: EnvironmentValues()))
        guard case let .color(color) = resolved else {
            Issue.record("Expected a color")
            return
        }
        #expect(!color.isClear)
    }

    @Test
    func separatorOnMaterialHasItsPlainColor() {
        let resolved = fill(SeparatorShapeStyle(), in: onMaterial)
        #expect(resolved == fill(SeparatorShapeStyle(), in: EnvironmentValues()))
        #expect(resolved != fill(HierarchicalShapeStyle.primary, in: onMaterial))
    }

    @Test
    func textOnMaterialGetsAForegroundColor() {
        var shape = _ShapeStyle_Shape(operation: .prepareText(level: 1), environment: onMaterial)
        ForegroundMaterialStyle(material: .regular)._apply(to: &shape)
        guard case let .preparedText(.foregroundColor(color)) = shape.result else {
            Issue.record("Expected a foreground color")
            return
        }
        #expect(color == Color(ContentStyle.ID.secondary))
    }
}
