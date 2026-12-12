import Foundation

/// Append-only log of received links, written before a link is handled so
/// that even a crash leaves a trace of it.
public struct Journal: Sendable {
    public let fileURL: URL

    public init(fileURL: URL = Journal.defaultURL) {
        self.fileURL = fileURL
    }

    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Logs/browser-picker.log")
    }

    public func record(_ message: String, at date: Date = Date()) {
        let line = Data("\(date.ISO8601Format()) \(message)\n".utf8)
        guard let handle = try? FileHandle(forWritingTo: fileURL) else {
            try? line.write(to: fileURL)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: line)
    }
}
