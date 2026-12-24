//
//  AppKitAccessibilityModifierTests.swift
//  OpenSwiftUITests

#if os(macOS)
import AppKit
import OpenSwiftUI
import OpenSwiftUITestsSupport
import Testing

@MainActor
private func accessibilityElements<Content: View>(_ content: Content) -> [NSAccessibilityElement] {
    let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: content)
    host.frame = frame
    window.contentView = host
    defer { window.close() }
    host.layoutSubtreeIfNeeded()
    return (host.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityElement }
}

@MainActor
private func onlyElement<Content: View>(_ content: Content) throws -> NSAccessibilityElement {
    let elements = accessibilityElements(content)
    #expect(elements.count == 1)
    return try #require(elements.first)
}

private func children(of element: NSAccessibilityElement) -> [NSAccessibilityElement] {
    (element.accessibilityChildren() ?? []).compactMap { $0 as? NSAccessibilityElement }
}

@MainActor
@Suite(.tags(.aigc))
struct AppKitAccessibilityModifierTests {
    private var box: some View {
        Color.red.frame(width: 40, height: 20)
    }

    @Test
    func labelValueAndHintReachOneElement() throws {
        let label = String("Volume")
        let element = try onlyElement(
            box.accessibilityLabel(label)
                .accessibilityValue("Half")
                .accessibilityHint(Text(verbatim: "Adjusts loudness"))
                .accessibilityIdentifier("volume")
        )
        #expect(element.accessibilityLabel() == "Volume")
        #expect(element.accessibilityValue() as? String == "Half")
        #expect(element.accessibilityHelp() == "Adjusts loudness")
        #expect(element.accessibilityIdentifier() == "volume")
        #expect(children(of: element).isEmpty)
    }

    @Test
    func theOlderFormsReachOneElement() throws {
        let element = try onlyElement(
            box.accessibility(label: Text(verbatim: "Volume"))
                .accessibility(value: Text(verbatim: "Half"))
                .accessibility(hint: Text(verbatim: "Adjusts loudness"))
                .accessibility(identifier: "volume")
        )
        #expect(element.accessibilityLabel() == "Volume")
        #expect(element.accessibilityValue() as? String == "Half")
        #expect(element.accessibilityHelp() == "Adjusts loudness")
        #expect(element.accessibilityIdentifier() == "volume")
        #expect(children(of: element).isEmpty)
    }

    @Test
    func aSecondAttachmentOfTheSameViewDescribesTheSameElement() throws {
        let element = try onlyElement(
            box.accessibilityLabel("Play").accessibilityValue(Text(verbatim: "On"))
        )
        #expect(element.accessibilityLabel() == "Play")
        #expect(element.accessibilityValue() as? String == "On")
        #expect(children(of: element).isEmpty)
    }

    @Test
    func aContainerKeepsItsOwnElement() throws {
        let element = try onlyElement(
            VStack {
                box.accessibilityLabel("Child")
                box
            }
            .accessibilityLabel("Group")
        )
        #expect(element.accessibilityLabel() == "Group")
        #expect(children(of: element).map { $0.accessibilityLabel() } == ["Child"])
    }

    @Test
    func hidingAnAttachmentRemovesItsElement() {
        #expect(accessibilityElements(box.accessibilityLabel("Box").accessibilityHidden(true)).isEmpty)
    }

    private var pair: some View {
        VStack {
            box.accessibilityLabel("First")
            box.accessibilityLabel("Second")
        }
    }

    @Test
    func containKeepsTheChildren() throws {
        let element = try onlyElement(pair.accessibilityElement(children: .contain).accessibilityLabel("Pair"))
        #expect(element.accessibilityLabel() == "Pair")
        #expect(children(of: element).map { $0.accessibilityLabel() } == ["First", "Second"])
    }

    @Test
    func combineMergesTheChildLabels() throws {
        let element = try onlyElement(pair.accessibilityElement(children: .combine))
        #expect(element.accessibilityLabel() == "First, Second")
        #expect(children(of: element).isEmpty)
    }

    @Test
    func combiningChildrenThatSayNothingMakesNoElement() {
        let texts = VStack {
            Text(verbatim: "One")
            Text(verbatim: "Two")
        }
        #expect(accessibilityElements(texts.accessibilityElement(children: .combine)).isEmpty)
    }

    @Test
    func combineStopsAtAnIgnoringChild() throws {
        let element = try onlyElement(
            VStack {
                pair.accessibilityElement().accessibilityLabel("Inner")
                box.accessibilityLabel("Other")
            }
            .accessibilityElement(children: .combine)
        )
        #expect(element.accessibilityLabel() == "Inner, Other")
        #expect(children(of: element).isEmpty)
    }

    @Test
    func ignoreDropsTheChildren() throws {
        let element = try onlyElement(pair.accessibilityElement())
        #expect(element.accessibilityLabel() == nil)
        #expect(children(of: element).isEmpty)
    }

    @Test
    func anActionAfterALabelMakesThatElementPressable() throws {
        var presses = 0
        let element = try onlyElement(box.accessibilityLabel("Play").accessibilityAction { presses += 1 })
        #expect(element.accessibilityLabel() == "Play")
        #expect(children(of: element).isEmpty)
        #expect(element.accessibilityPerformPress())
        #expect(presses == 1)
    }

    @Test
    func valueAndNamedActionAfterALabelDescribeOneElement() throws {
        var performed: [String] = []
        let element = try onlyElement(
            box.accessibilityLabel("Play")
                .accessibilityValue(Text(verbatim: "On"))
                .accessibilityAction(named: "Reset") { performed.append("reset") }
        )
        #expect(element.accessibilityLabel() == "Play")
        #expect(element.accessibilityValue() as? String == "On")
        #expect(children(of: element).isEmpty)
        let custom = try #require(element.accessibilityCustomActions())
        #expect(custom.map(\.name) == ["Reset"])
        _ = custom.first?.handler?()
        #expect(performed == ["reset"])
    }

    @Test
    func combineNamesLaterDefaultActionsAfterTheirChild() throws {
        var performed: [String] = []
        let element = try onlyElement(
            VStack {
                box.accessibilityLabel("First").accessibilityAction { performed.append("first") }
                box.accessibilityLabel("Second").accessibilityAction { performed.append("second") }
            }
            .accessibilityElement(children: .combine)
        )
        #expect(element.accessibilityPerformPress())
        let custom = try #require(element.accessibilityCustomActions())
        #expect(custom.map(\.name) == ["Second"])
        _ = custom.first?.handler?()
        #expect(performed == ["first", "second"])
    }

    @Test
    func aHiddenChildDoesNotHideItsStack() throws {
        let element = try onlyElement(
            VStack {
                box.accessibilityLabel("Child").accessibilityHidden(true)
            }
            .accessibilityLabel("Group")
        )
        #expect(element.accessibilityLabel() == "Group")
        #expect(children(of: element).isEmpty)
    }

    @Test
    func twoIdentifiersKeepTwoElements() throws {
        let element = try onlyElement(
            VStack {
                box.accessibilityIdentifier("inner")
            }
            .accessibilityIdentifier("outer")
        )
        #expect(element.accessibilityIdentifier() == "outer")
        #expect(children(of: element).map { $0.accessibilityIdentifier() } == ["inner"])
    }

    @Test
    func ignoreDropsAnEarlierLabel() throws {
        let element = try onlyElement(box.accessibilityLabel("Play").accessibilityElement())
        #expect(element.accessibilityLabel() == nil)
        #expect(children(of: element).isEmpty)
    }

    @Test
    func containKeepsTheOnlyChildOfAStack() throws {
        let element = try onlyElement(
            VStack {
                box.accessibilityLabel("Only")
            }
            .accessibilityElement(children: .contain)
        )
        #expect(children(of: element).map { $0.accessibilityLabel() } == ["Only"])
    }

    @Test
    func combineJoinsIdentifiers() throws {
        let element = try onlyElement(
            VStack {
                box.accessibilityIdentifier("first")
                box.accessibilityIdentifier("second")
            }
            .accessibilityElement(children: .combine)
        )
        #expect(element.accessibilityIdentifier() == "first-second")
        #expect(children(of: element).isEmpty)
    }
}
#endif
