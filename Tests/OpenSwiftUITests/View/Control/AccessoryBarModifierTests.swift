//
//  AccessoryBarModifierTests.swift
//  OpenSwiftUITests

@_spi(Private) @testable import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
@Suite(.tags(.aigc))
struct AccessoryBarModifierTests {
    @Test
    func theBarIsAboveTheView() {
        var made = 0
        let view = Text("below").accessoryBar { () -> Color in
            made += 1
            return .red
        }
        #expect(made == 1)
        #expect(type(of: view) == VStack<TupleView<(HStack<Color>, Text)>>.self)
    }

    private func findButtonAction(in value: Any) -> (() -> Void)? {
        let mirror = Mirror(reflecting: value)
        if String(describing: mirror.subjectType).hasPrefix("Button<"),
           let action = mirror.descendant("action") as? () -> Void {
            return action
        }
        for child in mirror.children {
            if let action = findButtonAction(in: child.value) {
                return action
            }
        }
        return nil
    }

    @Test
    func theInformationButtonFollowsTheView() throws {
        var fired = 0
        let view = Text("row").formInfoAction { fired += 1 }
        let name = String(describing: type(of: view))
        #expect(name.hasPrefix("HStack<TupleView<(Text, "))
        #expect(name.contains("Button<"))
        let action = try #require(findButtonAction(in: view))
        action()
        #expect(fired == 1)
    }
}
