// Copyright (C) 2026 Lubos Dolezel

import Foundation
@testable import OpenSwiftUI
import Testing

@MainActor
struct PreviewProviderTests {
    private struct Plain: PreviewProvider {
        static var previews: some View { Color.red }
    }

    private struct Watch: PreviewProvider {
        static var previews: some View {
            Color.red
            Color.blue
        }
        static var platform: PreviewPlatform? { .watchOS }
    }

    @Test
    func aToolReadsAProviderWithoutItsType() {
        let plain: any _PreviewProvider.Type = Plain.self
        #expect(plain._previews is Color)
        #expect(plain._platform == nil)

        // The value of the provider is used, not the default of the protocol.
        let watch: any _PreviewProvider.Type = Watch.self
        #expect(watch._previews is TupleView<(Color, Color)>)
        #expect(watch._platform == .watchOS)
    }

    @Test
    func previewLayoutIsATraitOfTheView() throws {
        let view = Color.red.previewLayout(.fixed(width: 30, height: 40))
        let content = try #require(view as? ModifiedContent<Color, _TraitWritingModifier<PreviewLayoutTraitKey>>)
        guard case let .fixed(width, height) = content.modifier.value else {
            Issue.record("not a fixed layout: \(content.modifier.value)")
            return
        }
        #expect(CGSize(width: width, height: height) == CGSize(width: 30, height: 40))
        guard case .device = PreviewLayoutTraitKey.defaultValue else {
            Issue.record("the default layout is not the device")
            return
        }
    }
}
