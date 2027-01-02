//
//  FocusableOptionsAll.swift
//  OpenSwiftUI

// Apple does not document this, so it stays out of the public interface.
@_spi(Private)
@available(OpenSwiftUI_v5_0, *)
extension FocusableOptions {
    // The value that SwiftUI's own getter returns on macOS 26.7.3: `fromMouse`,
    // `platformItemDrawsFocusRingMask`, and bit 1, whose name we don't know.
    public static var all: FocusableOptions { .init(rawValue: 0b111) }
}
