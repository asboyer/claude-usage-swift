import Foundation
import Testing
@testable import ClaudeUsageCore

struct LineReaderTests {
    private func lines(of text: String, chunkSize: Int) throws -> [String] {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("LineReaderTests-\(UUID().uuidString).jsonl")
        try Data(text.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return Array(LineReader(url: url, chunkSize: chunkSize))
    }

    @Test func readsLinesThatSpanChunks() throws {
        let text = "{\"a\":1}\n{\"type\":\"assistant\",\"long\":\"\(String(repeating: "x", count: 40))\"}\nlast"
        let expected = text.components(separatedBy: "\n")
        for chunkSize in [1, 3, 7, 64, 1 << 20] {
            #expect(try lines(of: text, chunkSize: chunkSize) == expected, "chunk size \(chunkSize)")
        }
    }

    @Test func skipsBlankLinesAndKeepsMultibyteCharacters() throws {
        // A 3-byte chunk splits each multibyte character, so a line is only decoded once it is whole.
        let text = "\n\nh\u{e9}llo \u{1F3B5}\n\n\u{4E16}\u{754C}\n"
        #expect(try lines(of: text, chunkSize: 3) == ["h\u{e9}llo \u{1F3B5}", "\u{4E16}\u{754C}"])
    }

    @Test func emptyAndMissingFilesYieldNothing() throws {
        #expect(try lines(of: "", chunkSize: 4).isEmpty)
        #expect(Array(LineReader(url: URL(fileURLWithPath: "/nonexistent/LineReaderTests.jsonl"))).isEmpty)
    }
}
