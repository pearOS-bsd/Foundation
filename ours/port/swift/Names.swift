// SPDX-License-Identifier: BSD-2-Clause
// Smaller Foundation API newer than the 5.3 overlay that programs of macOS 26.7.2 import.  Behaviour observed there
// (tests/parity/swift_parity.swift, section "names").
import _Concurrency

// MARK: - URL

extension URL {
    /// `encodingInvalidCharacters`: percent-encode what a URL may not contain (and write the host in IDNA); without
    /// it such a string is no URL.
    public init?(string: __shared String, encodingInvalidCharacters: Bool) {
        let text = encodingInvalidCharacters ? URL._pearEncoded(string) : (URL._pearIsValid(string) ? string : nil)
        guard let text else { return nil }
        self.init(string: text)
    }

    private static let _pearAllowed = CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~:/?#[]@!$&'()*+,;=%")

    private static func _pearEscapes(_ string: String) -> Bool {
        let c = Array(string.utf8)
        func hex(_ b: UInt8) -> Bool { (48...57).contains(b) || (65...70).contains(b) || (97...102).contains(b) }
        return c.indices.allSatisfy { c[$0] != 37 || ($0 + 2 < c.count && hex(c[$0 + 1]) && hex(c[$0 + 2])) }
    }

    /// scheme "://" authority, and what follows it
    private static func _pearSplit(_ string: String) -> (scheme: String, authority: String?, rest: String) {
        var rest = Substring(string)
        var scheme = ""
        if let colon = rest.firstIndex(of: ":"), colon != rest.startIndex, rest.first!.isLetter,
           rest[..<colon].allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "+-.".contains($0)) }) {
            scheme = String(rest[...colon])
            rest = rest[rest.index(after: colon)...]
        }
        guard rest.hasPrefix("//") else { return (scheme, nil, String(rest)) }
        rest = rest.dropFirst(2)
        let end = rest.firstIndex(where: { "/?#".contains($0) }) ?? rest.endIndex
        return (scheme, String(rest[..<end]), String(rest[end...]))
    }

    private static func _pearHostAndPort(_ authority: String) -> (user: String?, host: String, port: String?)? {
        var text = Substring(authority)
        var user: String?
        if let at = text.lastIndex(of: "\u{40}") {
            user = String(text[..<at])
            text = text[text.index(after: at)...]
        }
        var host = text
        var port: Substring?
        if text.hasPrefix("[") {
            guard let close = text.firstIndex(of: "]") else { return nil }
            host = text[...close]
            let tail = text[text.index(after: close)...]
            if !tail.isEmpty {
                guard tail.hasPrefix(":") else { return nil }
                port = tail.dropFirst()
            }
        } else if let colon = text.lastIndex(of: ":") {
            host = text[..<colon]
            port = text[text.index(after: colon)...]
        }
        if let port, !port.allSatisfy({ $0.isASCII && $0.isNumber }) { return nil }
        return (user, String(host), port.map(String.init))
    }

    private static func _pearIsValid(_ string: String) -> Bool {
        guard !string.isEmpty, string.unicodeScalars.allSatisfy(_pearAllowed.contains), _pearEscapes(string) else { return false }
        if let authority = _pearSplit(string).authority, _pearHostAndPort(authority) == nil { return false }
        return true
    }

    private static func _pearEncode(_ string: String, _ keep: String) -> String {
        var allowed = _pearAllowed
        allowed.remove(charactersIn: "[]#" + (_pearEscapes(string) ? "" : "%"))
        allowed.insert(charactersIn: keep)
        return string.addingPercentEncoding(withAllowedCharacters: allowed) ?? string
    }

    internal static func _pearEncoded(_ string: String) -> String? {
        guard !string.isEmpty else { return nil }
        let (scheme, authority, rest) = _pearSplit(string)
        var out = scheme
        if let authority {
            guard var (user, host, port) = _pearHostAndPort(authority) else { return nil }
            if !host.hasPrefix("[") {
                if host.unicodeScalars.contains(where: { !$0.isASCII }) {
                    guard let ascii = _pearIDNA(host) else { return nil }
                    host = ascii
                }
                guard host.unicodeScalars.allSatisfy(_pearAllowed.contains), _pearEscapes(host) else { return nil }
            }
            out += "//" + (user.map { _pearEncode($0, "") + "\u{40}" } ?? "") + host + (port.map { ":" + $0 } ?? "")
        }
        var tail = Substring(rest)
        var fragment: Substring?
        if let hash = tail.firstIndex(of: "#") {
            fragment = tail[tail.index(after: hash)...]
            tail = tail[..<hash]
        }
        out += _pearEncode(String(tail), "")
        if let fragment { out += "#" + _pearEncode(String(fragment), "") }
        return out
    }

    public static var homeDirectory: URL {
        URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    public static var applicationSupportDirectory: URL {
        URL(fileURLWithPath: NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true)[0],
            isDirectory: true)
    }

    public init(for directory: FileManager.SearchPathDirectory, in domain: FileManager.SearchPathDomainMask,
                appropriateFor url: URL? = nil, create shouldCreate: Bool = false) throws {
        self = try FileManager.default.url(for: directory, in: domain, appropriateFor: url, create: shouldCreate)
    }

    public func appending<S: StringProtocol>(components: S..., directoryHint: DirectoryHint = .inferFromPath) -> URL {
        var url = self
        for (n, component) in components.enumerated() {
            url = url.appending(component: component, directoryHint: n + 1 == components.count ? directoryHint : .isDirectory)
        }
        return url
    }

    /// The default URL format: scheme, host and the decoded path.
    public func formatted() -> String {
        var path = URLComponents(url: self, resolvingAgainstBaseURL: true)?.path ?? ""
        if path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        let scheme = self.scheme.map { $0 + ":" } ?? ""
        if let host = self.host, !host.isEmpty { return scheme + "//" + host + path }
        return scheme + path
    }

    public var resourceBytes: AsyncBytes { AsyncBytes(url: self) }

    public var lines: AsyncLineSequence<AsyncBytes> { resourceBytes.lines }

    /// The whole resource is read first, then handed out byte by byte.
    public struct AsyncBytes: AsyncSequence, Sendable {
        public typealias Element = UInt8

        public struct AsyncIterator: AsyncIteratorProtocol {
            internal let url: URL
            internal var data: Data.Iterator?

            public mutating func next() async throws -> UInt8? {
                if data == nil {
                    let bytes = url.isFileURL ? try Data(contentsOf: url) : try await URLSession.shared.data(from: url).0
                    data = bytes.makeIterator()
                }
                return data!.next()
            }
        }

        internal let url: URL

        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator(url: url, data: nil) }
    }
}

@_silgen_name("uidna_openUTS46")
private func _uidnaOpen(_ options: UInt32, _ status: UnsafeMutablePointer<Int32>) -> OpaquePointer?
@_silgen_name("uidna_nameToASCII_UTF8")
private func _uidnaASCII(_ idna: OpaquePointer, _ name: UnsafePointer<CChar>, _ length: Int32, _ out: UnsafeMutablePointer<CChar>,
                         _ capacity: Int32, _ info: UnsafeMutableRawPointer, _ status: UnsafeMutablePointer<Int32>) -> Int32
@_silgen_name("uidna_close")
private func _uidnaClose(_ idna: OpaquePointer)

private func _pearIDNA(_ host: String) -> String? {
    var status: Int32 = 0
    guard let idna = _uidnaOpen(0, &status) else { return nil }
    defer { _uidnaClose(idna) }
    var out = [CChar](repeating: 0, count: 512)
    // UIDNAInfo: its size, then flags
    var info: (Int16, Bool, Bool, UInt32, Int32, Int32) = (16, false, false, 0, 0, 0)
    let length = withUnsafeMutableBytes(of: &info) { info in
        host.withCString { _uidnaASCII(idna, $0, -1, &out, 511, info.baseAddress!, &status) }
    }
    let errors = info.3
    guard status <= 0, errors == 0, length > 0 else { return nil }
    return String(decoding: out[0..<Int(length)].map { UInt8(bitPattern: $0) }, as: UTF8.self)
}

extension URLComponents {
    public var encodedHost: String? {
        get { percentEncodedHost }
        set { percentEncodedHost = newValue }
    }
}

// MARK: - FileHandle, URLSession, NSKeyedUnarchiver

extension FileHandle {
    public func readToEnd() throws -> Data? {
        let data = try __readDataToEndOfFileAndReturnError()
        return data.isEmpty ? nil : data
    }

    public func offset() throws -> UInt64 {
        var offset: UInt64 = 0
        try __getOffset(&offset)
        return offset
    }

    @discardableResult
    public func seekToEnd() throws -> UInt64 {
        var offset: UInt64 = 0
        try __seek(toEndReturningOffset: &offset)
        return offset
    }
}

private final class _TransferBox: @unchecked Sendable {
    var task: URLSessionTask?
}

extension URLSession {
    private func _pearTransfer<T: Sendable>(
        _ delegate: URLSessionTaskDelegate?,
        _ make: (CheckedContinuation<T, any Error>) -> URLSessionTask
    ) async throws -> T {
        let box = _TransferBox()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = make(continuation)
                if let delegate { task.delegate = delegate }
                box.task = task
                task.resume()
            }
        } onCancel: {
            box.task?.cancel()
        }
    }

    public func data(from url: URL, delegate: URLSessionTaskDelegate? = nil) async throws -> (Data, URLResponse) {
        try await data(for: URLRequest(url: url), delegate: delegate)
    }

    /// The file is moved aside so that it outlives the completion handler.
    public func download(for request: URLRequest, delegate: URLSessionTaskDelegate? = nil) async throws -> (URL, URLResponse) {
        try await _pearTransfer(delegate) { (continuation: CheckedContinuation<(URL, URLResponse), any Error>) in
            downloadTask(with: request) { location, response, error in
                guard error == nil, let location, let response else {
                    continuation.resume(throwing: error ?? URLError(.unknown))
                    return
                }
                let kept = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                    .appendingPathComponent("CFNetworkDownload_" + UUID().uuidString.prefix(6) + ".tmp")
                do {
                    try FileManager.default.moveItem(at: location, to: kept)
                    continuation.resume(returning: (kept, response))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public func download(from url: URL, delegate: URLSessionTaskDelegate? = nil) async throws -> (URL, URLResponse) {
        try await download(for: URLRequest(url: url), delegate: delegate)
    }
}

extension NSKeyedUnarchiver {
    public static func unarchivedDictionary(keysOfClasses keyClasses: [AnyClass], objectsOfClasses objectClasses: [AnyClass],
                                            from data: Data) throws -> [AnyHashable: Any]? {
        try unarchivedObject(ofClasses: [NSDictionary.self] + keyClasses + objectClasses, from: data) as? [AnyHashable: Any]
    }
}

// MARK: - IndexSet, PersonNameComponents, Date

extension IndexSet {
    public init?(integersIn rangeSet: RangeSet<Int>) {
        self.init()
        for range in rangeSet.ranges {
            guard range.lowerBound >= 0 else { return nil }
            insert(integersIn: range)
        }
    }
}

private struct _PersonNameParseError: Error, CustomStringConvertible {
    var description: String { "ParseError()" }
}

extension PersonNameComponents {
    public init(namePrefix: String? = nil, givenName: String? = nil, middleName: String? = nil, familyName: String? = nil,
                nameSuffix: String? = nil, nickname: String? = nil, phoneticRepresentation: PersonNameComponents? = nil) {
        self.init()
        self.namePrefix = namePrefix
        self.givenName = givenName
        self.middleName = middleName
        self.familyName = familyName
        self.nameSuffix = nameSuffix
        self.nickname = nickname
        self.phoneticRepresentation = phoneticRepresentation
    }

    public init(_ string: String) throws {
        guard let parsed = PersonNameComponentsFormatter().personNameComponents(from: string) else {
            throw _PersonNameParseError()
        }
        self = parsed
    }

    public func formatted() -> String {
        PersonNameComponentsFormatter().string(from: self)
    }
}

extension Date: Strideable {
    public func distance(to other: Date) -> TimeInterval { other.timeIntervalSinceReferenceDate - timeIntervalSinceReferenceDate }
    public func advanced(by n: TimeInterval) -> Date { self + n }
}

// MARK: - Calendar, Locale

extension Calendar {
    public func dates(byAdding component: Calendar.Component, value: Int = 1, startingAt start: Date,
                      in range: Range<Date>? = nil, wrappingComponents: Bool = false) -> some Sendable & Sequence<Date> {
        _pearDates(start, range) { n in
            self.date(byAdding: component, value: n * value, to: start, wrappingComponents: wrappingComponents)
        }
    }

    public func dates(byAdding components: DateComponents, startingAt start: Date, in range: Range<Date>? = nil,
                      wrappingComponents: Bool = false) -> some Sendable & Sequence<Date> {
        _pearDates(start, range) { n in
            var times = DateComponents()
            for field: Calendar.Component in [.era, .year, .month, .day, .hour, .minute, .second, .weekday, .weekdayOrdinal,
                                              .quarter, .weekOfMonth, .weekOfYear, .yearForWeekOfYear, .nanosecond] {
                if let v = components.value(for: field) { times.setValue(n * v, for: field) }
            }
            return self.date(byAdding: times, to: start, wrappingComponents: wrappingComponents)
        }
    }

    private func _pearDates(_ start: Date, _ range: Range<Date>?,
                            _ nth: @escaping @Sendable (Int) -> Date?) -> UnfoldSequence<Date, Int> {
        sequence(state: 1) { n in
            guard let date = nth(n) else { return nil }
            n += 1
            if let range, !range.contains(date) { return nil }
            return date
        }
    }
}

extension Locale {
    public enum IdentifierType: Sendable {
        case icu
        case bcp47
        case cldr
    }

    public static func identifier(_ type: IdentifierType, from string: String) -> String {
        // a BCP 47 tag is read as one, anything else as an ICU identifier
        let icu = string.contains("-u-") || (string.contains("-") && !string.contains("_") && !string.contains("\u{40}"))
            ? _pearICU("uloc_forLanguageTag", string)
            : _pearICU("uloc_canonicalize", string)
        guard type != .icu else { return icu }
        let tag = _pearICU("uloc_toLanguageTag", icu)
        return type == .bcp47 ? tag : tag.replacingOccurrences(of: "-", with: "_")
    }

    public func identifier(_ type: IdentifierType) -> String {
        Locale.identifier(type, from: identifier)
    }
}

@_silgen_name("uloc_canonicalize")
private func _ulocCanonicalize(_ locale: UnsafePointer<CChar>, _ out: UnsafeMutablePointer<CChar>, _ capacity: Int32,
                               _ status: UnsafeMutablePointer<Int32>) -> Int32
@_silgen_name("uloc_forLanguageTag")
private func _ulocForTag(_ tag: UnsafePointer<CChar>, _ out: UnsafeMutablePointer<CChar>, _ capacity: Int32,
                         _ parsed: UnsafeMutablePointer<Int32>?, _ status: UnsafeMutablePointer<Int32>) -> Int32
@_silgen_name("uloc_toLanguageTag")
private func _ulocToTag(_ locale: UnsafePointer<CChar>, _ out: UnsafeMutablePointer<CChar>, _ capacity: Int32,
                        _ strict: Int8, _ status: UnsafeMutablePointer<Int32>) -> Int32

private func _pearICU(_ function: String, _ input: String) -> String {
    var status: Int32 = 0
    var out = [CChar](repeating: 0, count: 257)
    let length = input.withCString { text -> Int32 in
        switch function {
        case "uloc_canonicalize": return _ulocCanonicalize(text, &out, 256, &status)
        case "uloc_forLanguageTag": return _ulocForTag(text, &out, 256, nil, &status)
        default: return _ulocToTag(text, &out, 256, 0, &status)
        }
    }
    guard status <= 0, length >= 0, length <= 256 else { return input }
    return String(decoding: out[0..<Int(length)].map { UInt8(bitPattern: $0) }, as: UTF8.self)
}

// MARK: - UndoManager's notification messages

extension UndoManager {
    public struct WillUndoChangeMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerWillUndoChangeNotification") }
        public init() {}
        @MainActor public static func makeMessage(_ notification: Notification) -> WillUndoChangeMessage? { .init() }
    }

    public struct DidUndoChangeMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerDidUndoChangeNotification") }
        public var groupIsDiscardable: Bool
        public init(groupIsDiscardable: Bool) { self.groupIsDiscardable = groupIsDiscardable }
        @MainActor public static func makeMessage(_ notification: Notification) -> DidUndoChangeMessage? {
            .init(groupIsDiscardable: _pearDiscardable(notification))
        }
        @MainActor public static func makeNotification(_ message: DidUndoChangeMessage) -> Notification {
            _pearDiscardableNotification(name, message.groupIsDiscardable)
        }
    }

    public struct WillRedoChangeMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerWillRedoChangeNotification") }
        public init() {}
        @MainActor public static func makeMessage(_ notification: Notification) -> WillRedoChangeMessage? { .init() }
    }

    public struct DidRedoChangeMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerDidRedoChangeNotification") }
        public var groupIsDiscardable: Bool
        public init(groupIsDiscardable: Bool) { self.groupIsDiscardable = groupIsDiscardable }
        @MainActor public static func makeMessage(_ notification: Notification) -> DidRedoChangeMessage? {
            .init(groupIsDiscardable: _pearDiscardable(notification))
        }
        @MainActor public static func makeNotification(_ message: DidRedoChangeMessage) -> Notification {
            _pearDiscardableNotification(name, message.groupIsDiscardable)
        }
    }

    public struct CheckpointMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerCheckpointNotification") }
        public init() {}
        @MainActor public static func makeMessage(_ notification: Notification) -> CheckpointMessage? { .init() }
    }

    public struct DidOpenUndoGroupMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerDidOpenUndoGroupNotification") }
        public init() {}
        @MainActor public static func makeMessage(_ notification: Notification) -> DidOpenUndoGroupMessage? { .init() }
    }

    public struct DidCloseUndoGroupMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerDidCloseUndoGroupNotification") }
        public var groupIsDiscardable: Bool
        public init(groupIsDiscardable: Bool) { self.groupIsDiscardable = groupIsDiscardable }
        @MainActor public static func makeMessage(_ notification: Notification) -> DidCloseUndoGroupMessage? {
            .init(groupIsDiscardable: _pearDiscardable(notification))
        }
        @MainActor public static func makeNotification(_ message: DidCloseUndoGroupMessage) -> Notification {
            _pearDiscardableNotification(name, message.groupIsDiscardable)
        }
    }

    public struct WillCloseUndoGroupMessage: NotificationCenter.MainActorMessage, Sendable {
        public typealias Subject = UndoManager
        public static var name: Notification.Name { Notification.Name("NSUndoManagerWillCloseUndoGroupNotification") }
        public init() {}
        @MainActor public static func makeMessage(_ notification: Notification) -> WillCloseUndoGroupMessage? { .init() }
    }
}

private func _pearDiscardable(_ notification: Notification) -> Bool {
    notification.userInfo?["NSUndoManagerGroupIsDiscardableKey"] as? Bool ?? false
}

private func _pearDiscardableNotification(_ name: Notification.Name, _ discardable: Bool) -> Notification {
    Notification(name: name, object: nil, userInfo: ["NSUndoManagerGroupIsDiscardableKey": NSNumber(value: discardable)])
}
