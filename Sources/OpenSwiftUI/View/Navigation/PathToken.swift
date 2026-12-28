//
//  PathToken.swift
//  OpenSwiftUI
//
//  Status: Only the cases and conformances are known, from the names SwiftUI exports. What the data holds is not.

public import Foundation

/// The serialized place in a navigation hierarchy that System Settings keeps.
@_spi(Private)
@available(OpenSwiftUI_v4_0, *)
public enum PathToken: Equatable, Codable {
    case navigationPath(Data)
    case pathTokens([Data])
}
