// SPDX-License-Identifier: BSD-2-Clause
// Asynchronous bytes and lines, and the unit usage of measurement formatting: API that system libraries name and
// swift-foundation does not have.
import _Concurrency

public struct AsyncLineSequence<Base: AsyncSequence>: AsyncSequence where Base.Element == UInt8 {
    public typealias Element = String

    public struct AsyncIterator: AsyncIteratorProtocol {
        internal var bytes: Base.AsyncIterator
        internal var pending: UInt8?

        // lines end at LF, CR LF or CR; empty ones are skipped, as Apple's
        public mutating func next() async rethrows -> String? {
            var line: [UInt8] = []
            while let byte = try await bytes.next() {
                if byte == 10 || byte == 13 {
                    if line.isEmpty { continue }
                    return String(decoding: line, as: UTF8.self)
                }
                line.append(byte)
            }
            return line.isEmpty ? nil : String(decoding: line, as: UTF8.self)
        }
    }

    internal var base: Base

    public func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(bytes: base.makeAsyncIterator())
    }
}

extension AsyncSequence where Element == UInt8 {
    public var lines: AsyncLineSequence<Self> { AsyncLineSequence(base: self) }
}

extension FileHandle {
    public struct AsyncBytes: AsyncSequence {
        public typealias Element = UInt8

        public struct AsyncIterator: AsyncIteratorProtocol {
            internal var handle: FileHandle
            internal var buffer: [UInt8] = []
            internal var index = 0

            public mutating func next() async throws -> UInt8? {
                if index == buffer.count {
                    buffer = [UInt8](try handle.read(upToCount: 16384) ?? Data())
                    index = 0
                    if buffer.isEmpty { return nil }
                }
                defer { index += 1 }
                return buffer[index]
            }
        }

        internal var handle: FileHandle

        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator(handle: handle) }
    }

    public var bytes: AsyncBytes { AsyncBytes(handle: self) }
}

extension URLSession {
    /// The whole response is read first, then handed out byte by byte.
    public struct AsyncBytes: AsyncSequence {
        public typealias Element = UInt8

        public struct AsyncIterator: AsyncIteratorProtocol {
            internal var data: Data.Iterator

            public mutating func next() async throws -> UInt8? { data.next() }
        }

        internal var data: Data

        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator(data: data.makeIterator()) }
    }

    public func bytes(for request: URLRequest, delegate: URLSessionTaskDelegate? = nil) async throws -> (AsyncBytes, URLResponse) {
        let (data, response) = try await self.data(for: request, delegate: delegate)
        return (AsyncBytes(data: data), response)
    }

    public func bytes(from url: URL, delegate: URLSessionTaskDelegate? = nil) async throws -> (AsyncBytes, URLResponse) {
        try await bytes(for: URLRequest(url: url), delegate: delegate)
    }
}

public struct MeasurementFormatUnitUsage<UnitType: Dimension>: Codable, Hashable, Sendable {
    internal var usage: String

    internal init(_ usage: String) { self.usage = usage }

    public static var general: Self { Self("default") }
    public static var asProvided: Self { Self("asProvided") }
}
