//
//  TextTimeDataLayoutTests.swift
//  OpenSwiftUICoreTests
//

#if OPENSWIFTUI_DARLING
import Foundation
@_spi(Private) @testable import OpenSwiftUICore
import Testing

struct TextTimeDataLayoutTests {
    @Test
    func updatingDateTextsLayOut() throws {
        let date = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let texts = [
            Text(date, style: .relative),
            Text(date, style: .offset),
            Text(date, style: .timer),
            Text(timerInterval: date ... date.addingTimeInterval(600)),
        ]
        let environment = EnvironmentValues()
        for text in texts {
            let (storage, properties) = text.resolveAttributedStringAndProperties(
                in: environment,
                includeDefaultAttributes: true,
                options: Text.ResolveOptions(for: environment),
                idiom: nil
            )
            #expect(properties.features.contains(.checkInterpolationStrategy))
            let resolved = ResolvedStyledText.styledText(
                storage: storage,
                environment: environment,
                features: properties.features,
                writingMode: nil
            )
            // Fails here rather than aborting in an abstract method below.
            try #require(resolved is ResolvedStyledText.StringDrawing)
            #expect(resolved.sizeThatFits(.unspecified).width > 0)
            _ = resolved.spacing()
        }
    }
}
#endif
