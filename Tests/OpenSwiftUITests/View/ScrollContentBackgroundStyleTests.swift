//
//  ScrollContentBackgroundStyleTests.swift
//  OpenSwiftUITests

#if os(macOS)
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
struct ScrollContentBackgroundStyleTests {
    @Test
    func defaultIsNil() {
        #expect(EnvironmentValues().scrollContentBackgroundStyle == nil)
    }

    @Test
    func environmentRoundTripsStyleAndNil() {
        var env = EnvironmentValues()
        env.scrollContentBackgroundStyle = AnyShapeStyle(Color.red)
        #expect(env.scrollContentBackgroundStyle != nil)
        env.scrollContentBackgroundStyle = nil
        #expect(env.scrollContentBackgroundStyle == nil)
    }

    @Test
    func modifierProducesModifiedView() throws {
        let styled = ScrollView { EmptyView() }.scrollContentBackground(Color.red)
        let styledModified = try #require(
            styled as? ModifiedContent<ScrollView<EmptyView>, _EnvironmentKeyWritingModifier<AnyShapeStyle?>>
        )
        #expect(styledModified.modifier.value != nil)

        let cleared = ScrollView { EmptyView() }.scrollContentBackground(Color?.none)
        let clearedModified = try #require(
            cleared as? ModifiedContent<ScrollView<EmptyView>, _EnvironmentKeyWritingModifier<AnyShapeStyle?>>
        )
        #expect(clearedModified.modifier.value == nil)
    }
}
#endif
