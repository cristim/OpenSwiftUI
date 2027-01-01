//
//  TextDateTests.swift
//  OpenSwiftUICoreTests
//

import Foundation
@_spi(Private) @testable import OpenSwiftUICore
import OpenSwiftUITestsSupport
import Testing

@Suite(.tags(.aigc))
struct TextDateStyleTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test
    func dateStyleCodableRoundTripsAllStorageKinds() throws {
        let configuredRelative = Text.DateStyle.relative(
            unitConfiguration: .init(
                units: [.day, .hour],
                style: .brief
            )
        )
        let styles: [Text.DateStyle] = [
            .time,
            .date,
            .relative,
            .offset,
            .timer,
            configuredRelative,
        ]

        for style in styles {
            let data = try JSONEncoder().encode(style)
            let decoded = try JSONDecoder().decode(Text.DateStyle.self, from: data)
            #expect(decoded == style)
        }
    }

    @Test
    func dateStyleCodableUsesStableStorageValues() throws {
        let styles: [Text.DateStyle] = [.time, .date, .relative, .offset, .timer]

        for (rawValue, style) in styles.enumerated() {
            let data = try JSONEncoder().encode(style)
            let object = try #require(
                JSONSerialization.jsonObject(with: data) as? [String: Any]
            )
            #expect(object["storage"] as? Int == rawValue)
            #expect(object["unitConfiguration"] == nil)
        }
    }

    @Test
    func dateStyleCodableRejectsUnknownStorage() {
        let data = Data(#"{"storage":5}"#.utf8)

        #expect(throws: Text.DateStyle.Errors.self) {
            try JSONDecoder().decode(Text.DateStyle.self, from: data)
        }
    }

    @Test(arguments: [
        #"{"storage":2,"unitConfiguration":{"units":16,"style":999}}"#,
        #"{"storage":2,"unitConfiguration":{"style":1}}"#,
        #"{"storage":2,"unitConfiguration":"invalid"}"#,
    ])
    func dateStyleCodableIgnoresInvalidOptionalConfiguration(json: String) throws {
        let decoded = try JSONDecoder().decode(
            Text.DateStyle.self,
            from: Data(json.utf8)
        )

        #expect(decoded == .relative)
    }

    @Test
    func dateRangeAndDateIntervalUseEquivalentStorage() {
        let end = start.addingTimeInterval(3_600)
        let interval = DateInterval(start: start, end: end)

        #expect(Text(start ... end) == Text(interval))
        #expect(Text(interval) != Text(DateInterval(
            start: start,
            end: end.addingTimeInterval(1)
        )))
    }

    @Test
    func dateStyleInitializersParticipateInTextEquality() {
        #expect(Text(start, style: .date) == Text(start, style: .date))
        #expect(Text(start, style: .time) == Text(start, style: .time))
        #expect(Text(start, style: .date) != Text(start, style: .time))
    }

    @Test
    func dateStyleUsesPlainDateFormat() {
        let format = Date.FormatStyle()
            .year(.defaultDigits)
            .month(.wide)
            .day(.defaultDigits)

        #expect(Text(start, style: .date) == Text(start, format: format))
        #expect(Text(start, style: .date) != Text(start, format: format.attributedStyle))
    }

    @Test
    func timeStyleUsesMinuteAndPeriodBoundaries() {
        let format = WhitespaceRemovingFormatStyle<
            Date.FormatStyle.Attributed,
            AttributeScopes.FoundationAttributes.DateFieldAttribute
        >(
            base: Date.FormatStyle()
                .hour(.defaultDigits(amPM: .abbreviated))
                .minute(.defaultDigits)
                .attributedStyle,
            prefixValue: .minute,
            suffixValue: .amPM
        )

        #expect(Text(start, style: .time) == Text(start, format: format))
    }

    @Test
    func dateInterpolationsPreserveTextStorage() {
        let end = start.addingTimeInterval(3_600)
        let range = start...end
        let interval = DateInterval(start: start, end: end)
        let actual: LocalizedStringKey = "Date: \(start, style: .date); range: \(range); interval: \(interval)"
        let expected: LocalizedStringKey = "Date: \(Text(start, style: .date)); range: \(Text(range)); interval: \(Text(interval))"

        #expect(actual == expected)
        #expect(actual.key == "Date: %@; range: %@; interval: %@")
    }

    @Test
    func currentDateTextEqualityIncludesFormatAndTimeZone() {
        let utc = TimeZone(secondsFromGMT: 0)!
        let offset = TimeZone(secondsFromGMT: 3_600)!
        let format = Text(dateFormat: "HH:mm")
        let template = Text(dateFormatTemplate: "HH:mm")

        #expect(format == Text(dateFormat: "HH:mm"))
        #expect(template == Text(dateFormatTemplate: "HH:mm"))
        #expect(format != template)
        #expect(format != Text(dateFormat: "HH:mm:ss"))
        #expect(template != Text(dateFormatTemplate: "HHmmss"))
        #expect(format != Text(dateFormat: "HH:mm", timeZone: utc))
        #expect(template != Text(dateFormatTemplate: "HH:mm", timeZone: utc))
        #expect(Text(dateFormat: "HH:mm", timeZone: utc) == Text(dateFormat: "HH:mm", timeZone: utc))
        #expect(Text(dateFormat: "HH:mm", timeZone: utc) != Text(dateFormat: "HH:mm", timeZone: offset))
        #expect(Text(dateFormatTemplate: "HH:mm", timeZone: utc) == Text(dateFormatTemplate: "HH:mm", timeZone: utc))
        #expect(Text(dateFormatTemplate: "HH:mm", timeZone: utc) != Text(dateFormatTemplate: "HH:mm", timeZone: offset))
    }

    @Test
    func progressTextDefaultsToCountingUp() {
        let end = start.addingTimeInterval(600)
        let range = start...end
        let text = Text(progressInterval: range)

        #expect(text == Text(progressInterval: range, countsDown: false))
        #expect(text != Text(progressInterval: range, countsDown: true))
        #expect(text != Text(progressInterval: start...end.addingTimeInterval(1)))
        #expect(text != Text(range))
    }
}
