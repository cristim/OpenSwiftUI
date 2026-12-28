//
//  PathToken.swift
//  OpenSwiftUI
//
//  Status: Only the cases and conformances are known, from the names SwiftUI exports. What the data holds, and the
//  label of navigationPath, which is also its key when encoded, are guesses.

public import Foundation

/// Guess: a place in a navigation hierarchy, serialized.
@_spi(Private)
@available(OpenSwiftUI_v4_0, *)
public enum PathToken: Equatable, Codable {
    case navigationPath(data: Data)
    case pathTokens([Data])
}
