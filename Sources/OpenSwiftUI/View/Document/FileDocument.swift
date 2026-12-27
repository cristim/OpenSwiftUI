//
//  FileDocument.swift
//  OpenSwiftUI

#if os(macOS)
public import Foundation
public import UniformTypeIdentifiers

/// A document that reads and writes a value as a file wrapper.
@available(OpenSwiftUI_v2_0, *)
@preconcurrency
public protocol FileDocument: Sendable {
    static var readableContentTypes: [UTType] { get }

    static var writableContentTypes: [UTType] { get }

    init(configuration: ReadConfiguration) throws

    typealias ReadConfiguration = FileDocumentReadConfiguration

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper

    typealias WriteConfiguration = FileDocumentWriteConfiguration
}

@available(OpenSwiftUI_v2_0, *)
extension FileDocument {
    public static var writableContentTypes: [UTType] {
        readableContentTypes
    }
}

@available(OpenSwiftUI_v2_0, *)
public struct FileDocumentReadConfiguration {
    public let contentType: UTType
    public let file: FileWrapper
}

@available(*, unavailable)
extension FileDocumentReadConfiguration: Sendable {}

@available(OpenSwiftUI_v2_0, *)
public struct FileDocumentWriteConfiguration {
    public let contentType: UTType
    public let existingFile: FileWrapper?
}

@available(*, unavailable)
extension FileDocumentWriteConfiguration: Sendable {}

/// Writes the document to the URL the save panel returned. The panel has asked before it gives a path that exists.
@available(OpenSwiftUI_v2_0, *)
func writeDocument<D: FileDocument>(
    _ document: D,
    contentType: UTType,
    to url: URL
) -> Result<URL, any Error> {
    Result {
        let wrapper = try document.fileWrapper(
            configuration: FileDocumentWriteConfiguration(contentType: contentType, existingFile: nil)
        )
        try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)
        return url
    }
}
#endif
