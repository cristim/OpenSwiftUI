//
//  FileDocumentTests.swift
//  OpenSwiftUITests

#if os(macOS)
import Foundation
@testable import OpenSwiftUI
import Testing
import UniformTypeIdentifiers

private struct TextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }

    var text: String
    var isFolder = false
    var fails = false

    init(text: String, isFolder: Bool = false, fails: Bool = false) {
        self.text = text
        self.isFolder = isFolder
        self.fails = fails
    }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        if fails {
            throw CocoaError(.coderInvalidValue)
        }
        let file = FileWrapper(regularFileWithContents: Data(text.utf8))
        return isFolder ? FileWrapper(directoryWithFileWrappers: ["text.txt": file]) : file
    }
}

private func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    try body(directory)
}

private func errorCode(_ result: Result<URL, any Error>) -> CocoaError.Code? {
    guard case let .failure(error) = result else { return nil }
    return (error as? CocoaError)?.code
}

private func write(_ document: TextDocument, to url: URL) -> Result<URL, any Error> {
    writeDocument(document, contentType: .plainText, to: url)
}

struct FileDocumentTests {
    @Test
    func writableTypesDefaultToReadableTypes() {
        #expect(TextDocument.writableContentTypes == [.plainText])
    }

    @Test
    func writesANewFileAndANewFolder() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("a.txt")
            #expect(try write(TextDocument(text: "new"), to: file).get() == file)
            #expect(try String(contentsOf: file, encoding: .utf8) == "new")

            let folder = directory.appendingPathComponent("b.bundle")
            #expect(try write(TextDocument(text: "inside", isFolder: true), to: folder).get() == folder)
            let child = folder.appendingPathComponent("text.txt")
            #expect(try String(contentsOf: child, encoding: .utf8) == "inside")
        }
    }

    @Test
    func replacesAnExistingFileAndALink() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("a.txt")
            try Data("old".utf8).write(to: file)
            let link = directory.appendingPathComponent("link.txt")
            let missing = directory.appendingPathComponent("missing.txt").path
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: missing)

            for url in [file, link] {
                #expect(try write(TextDocument(text: "new"), to: url).get() == url)
                #expect(try String(contentsOf: url, encoding: .utf8) == "new")
            }
            // The link is replaced, not followed.
            #expect(!FileManager.default.fileExists(atPath: missing))
        }
    }

    @Test
    func reportsDocumentAndWriteErrors() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("a.txt")
            #expect(errorCode(write(TextDocument(text: "new", fails: true), to: file)) == .coderInvalidValue)
            #expect(!FileManager.default.fileExists(atPath: file.path))

            try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path)
            defer {
                try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
            }
            #expect(throws: (any Error).self) {
                try write(TextDocument(text: "new"), to: file).get()
            }
            #expect(!FileManager.default.fileExists(atPath: file.path))
        }
    }
}
#endif
