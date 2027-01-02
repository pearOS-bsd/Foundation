// SPDX-License-Identifier: BSD-2-Clause
// Swift API that the frameworks Finder loads import from Foundation and the 5.3 overlay does not have.
import _Concurrency

// MARK: - URL

extension URL {
    private func directory(_ hint: DirectoryHint, _ path: String) -> Bool {
        switch hint {
        case .isDirectory: return true
        case .notDirectory: return false
        case .inferFromPath: return path.hasSuffix("/")
        case .checkFileSystem:
            guard isFileURL else { return path.hasSuffix("/") }
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: appendingPathComponent(path, isDirectory: false).path,
                                                        isDirectory: &isDirectory)
            return exists ? isDirectory.boolValue : path.hasSuffix("/")
        }
    }

    public func appending<S: StringProtocol>(path: S, directoryHint: DirectoryHint = .inferFromPath) -> URL {
        var text = String(path)
        if hasDirectoryPath || !self.path.isEmpty { while text.hasPrefix("/") { text.removeFirst() } }
        return appendingPathComponent(text, isDirectory: directory(directoryHint, text))
    }

    /// macOS 26 treats a slash in a component as a separator too.
    public func appending<S: StringProtocol>(component: S, directoryHint: DirectoryHint = .inferFromPath) -> URL {
        appending(path: component, directoryHint: directoryHint)
    }

    public mutating func append<S: StringProtocol>(path: S, directoryHint: DirectoryHint = .inferFromPath) {
        self = appending(path: path, directoryHint: directoryHint)
    }

    public mutating func append<S: StringProtocol>(component: S, directoryHint: DirectoryHint = .inferFromPath) {
        self = appending(component: component, directoryHint: directoryHint)
    }

    public func appending(queryItems: [URLQueryItem]) -> URL {
        guard var parts = URLComponents(url: self, resolvingAgainstBaseURL: false) else { return self }
        parts.queryItems = (parts.queryItems ?? []) + queryItems
        return parts.url(relativeTo: baseURL) ?? self
    }

    public mutating func append(queryItems: [URLQueryItem]) {
        self = appending(queryItems: queryItems)
    }

    public static var temporaryDirectory: URL {
        URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    }

    public static var cachesDirectory: URL {
        URL(fileURLWithPath: NSSearchPathForDirectoriesInDomains(.cachesDirectory, .userDomainMask, true)[0], isDirectory: true)
    }
}

extension UUID: Comparable {
    public static func < (lhs: UUID, rhs: UUID) -> Bool {
        withUnsafeBytes(of: lhs.uuid) { a in
            withUnsafeBytes(of: rhs.uuid) { b in a.lexicographicallyPrecedes(b) }
        }
    }
}

// MARK: - NSCoder, NSFileHandle, NSURLSession

extension NSCoder {
    public func decodeArrayOfObjects<DecodedObjectType>(ofClass cls: DecodedObjectType.Type, forKey key: String)
        -> [DecodedObjectType]? where DecodedObjectType: NSObject, DecodedObjectType: NSSecureCoding {
        decodeObject(of: [NSArray.self, cls], forKey: key) as? [DecodedObjectType]
    }

    public func decodeDictionary<Key, DecodedObject>(withKeyClass keyClass: Key.Type, objectClass: DecodedObject.Type,
                                                     forKey key: String) -> [Key: DecodedObject]?
        where Key: NSObject, Key: NSCopying, Key: NSSecureCoding, DecodedObject: NSObject, DecodedObject: NSSecureCoding {
        decodeObject(of: [NSDictionary.self, keyClass, objectClass], forKey: key) as? [Key: DecodedObject]
    }
}

extension FileHandle {
    public func read(upToCount count: Int) throws -> Data? {
        let data = try __readDataUp(toLength: count)
        return data.isEmpty ? nil : data
    }

    public func write<T: DataProtocol>(contentsOf data: T) throws {
        for region in data.regions {
            try __write(Data(region), error: ())
        }
    }
}

private final class _TaskBox: @unchecked Sendable {
    var task: URLSessionDataTask?
}

extension URLSession {
    public func data(for request: URLRequest, delegate: URLSessionTaskDelegate? = nil) async throws -> (Data, URLResponse) {
        let box = _TaskBox()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = dataTask(with: request) { data, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: (data ?? Data(), response!))
                    }
                }
                if let delegate = delegate { task.delegate = delegate }
                box.task = task
                task.resume()
            }
        } onCancel: {
            box.task?.cancel()
        }
    }
}

// ICU's number formatter for a skeleton
@_silgen_name("unumf_openForSkeletonAndLocale")
private func unumfOpen(_ skeleton: UnsafePointer<UInt16>, _ length: Int32, _ locale: UnsafePointer<CChar>,
                       _ error: UnsafeMutablePointer<Int32>) -> OpaquePointer?
@_silgen_name("unumf_openResult")
private func unumfResult(_ error: UnsafeMutablePointer<Int32>) -> OpaquePointer?
@_silgen_name("unumf_formatDouble")
private func unumfFormat(_ formatter: OpaquePointer, _ value: Double, _ result: OpaquePointer, _ error: UnsafeMutablePointer<Int32>)
@_silgen_name("unumf_resultToString")
private func unumfString(_ result: OpaquePointer, _ buffer: UnsafeMutablePointer<UInt16>, _ capacity: Int32,
                         _ error: UnsafeMutablePointer<Int32>) -> Int32
@_silgen_name("unumf_close")
private func unumfClose(_ formatter: OpaquePointer)
@_silgen_name("unumf_closeResult")
private func unumfCloseResult(_ result: OpaquePointer)

internal func _pearNumberIfAble(_ skeleton: String, _ locale: Locale, _ value: Double) -> String? {
    var error: Int32 = 0
    let units = Array(skeleton.utf16)
    guard let formatter = locale.identifier.withCString({ unumfOpen(units, Int32(units.count), $0, &error) }), error <= 0 else {
        return nil
    }
    defer { unumfClose(formatter) }
    guard let result = unumfResult(&error) else { return nil }
    defer { unumfCloseResult(result) }
    unumfFormat(formatter, value, result, &error)
    var buffer = [UInt16](repeating: 0, count: 200)
    let length = unumfString(result, &buffer, 200, &error)
    guard error <= 0, length >= 0 else { return nil }
    return String(decoding: buffer[0..<Int(length)], as: UTF16.self)
}

internal func _pearNumber(_ skeleton: String, _ locale: Locale, _ value: Double) -> String {
    _pearNumberIfAble(skeleton, locale, value) ?? String(value)
}

// MARK: - Date.ComponentsFormatStyle

extension Date {
    /// A range of dates as amounts of calendar units. swift-foundation has only a stub of it.
    public struct ComponentsFormatStyle: Foundation.FormatStyle {
        public struct Field: Codable, Hashable, Sendable {
            enum Option: Int, Codable, Hashable, CaseIterable, Comparable {
                case year, month, week, day, hour, minute, second

                var component: Calendar.Component {
                    switch self {
                    case .year: return .year
                    case .month: return .month
                    case .week: return .weekOfMonth
                    case .day: return .day
                    case .hour: return .hour
                    case .minute: return .minute
                    case .second: return .second
                    }
                }

                init?(component: Calendar.Component) {
                    switch component {
                    case .year: self = .year
                    case .month: self = .month
                    case .weekOfYear, .weekOfMonth: self = .week
                    case .day: self = .day
                    case .hour: self = .hour
                    case .minute: self = .minute
                    case .second: self = .second
                    default: return nil
                    }
                }

                static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue > rhs.rawValue }
            }

            var option: Option
            public static var year: Field { Field(option: .year) }
            public static var month: Field { Field(option: .month) }
            public static var week: Field { Field(option: .week) }
            public static var day: Field { Field(option: .day) }
            public static var hour: Field { Field(option: .hour) }
            public static var minute: Field { Field(option: .minute) }
            public static var second: Field { Field(option: .second) }
        }

        public struct Style: Codable, Hashable, Sendable {
            internal var width: Int
            public static var wide: Style { Style(width: 0) }
            public static var abbreviated: Style { Style(width: 1) }
            public static var condensedAbbreviated: Style { Style(width: 2) }
            public static var narrow: Style { Style(width: 3) }
            public static var spellOut: Style { Style(width: 4) }
        }

        public var style: Style
        public var locale: Locale
        public var calendar: Calendar
        public var fields: Set<Field>
        public var isPositive = true

        public init(style: Style, locale: Locale = .autoupdatingCurrent, calendar: Calendar = .autoupdatingCurrent,
                    fields: Set<Field>? = nil) {
            self.style = style
            self.locale = locale
            self.calendar = calendar
            self.fields = fields ?? [.year, .month, .week, .day, .hour, .minute, .second]
        }

        public func locale(_ locale: Locale) -> Self {
            var new = self
            new.locale = locale
            return new
        }

        public func format(_ value: Range<Date>) -> String {
            let formatter = DateComponentsFormatter()
            var calendar = self.calendar
            calendar.locale = locale
            formatter.calendar = calendar
            switch style.width {
            case 0: formatter.unitsStyle = .full
            case 1: formatter.unitsStyle = .short
            case 2: formatter.unitsStyle = .brief
            case 3: formatter.unitsStyle = .abbreviated
            default: formatter.unitsStyle = .spellOut
            }
            let units: [NSCalendar.Unit] = [.year, .month, .weekOfMonth, .day, .hour, .minute, .second]
            var allowed: NSCalendar.Unit = []
            for field in fields { allowed.insert(units[field.option.rawValue]) }
            formatter.allowedUnits = allowed
            return formatter.string(from: value.lowerBound, to: value.upperBound) ?? ""
        }
    }
}
