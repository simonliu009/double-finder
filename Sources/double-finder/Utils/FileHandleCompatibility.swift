import Foundation

/// FileHandle's throwing read/write/seek APIs arrived in macOS 10.15.4.
/// These file-backed call sites also run on Catalina 10.15.0–10.15.3.
enum FileHandleCompatibility {
    static func read(upToCount count: Int, from handle: FileHandle) throws -> Data {
        if #available(macOS 10.15.4, *) {
            return try handle.read(upToCount: count) ?? Data()
        }
        return handle.readData(ofLength: count)
    }

    static func write(_ data: Data, to handle: FileHandle) throws {
        if #available(macOS 10.15.4, *) {
            try handle.write(contentsOf: data)
        } else {
            handle.write(data)
        }
    }

    static func seekToEnd(of handle: FileHandle) throws -> UInt64 {
        if #available(macOS 10.15.4, *) {
            return try handle.seekToEnd()
        }
        return handle.seekToEndOfFile()
    }
}
