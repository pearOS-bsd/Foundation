//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014-2023 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

// Modified for pearOS: declarations of swift-foundation 6.3.3 (FormatStyle, Locale.LanguageCode, URL.DirectoryHint,
// the public face of Date.ISO8601FormatStyle) taken into the module of the 5.3 overlay. Availability attributes and
// the parts that need the rest of swift-foundation are left out. The bodies of ISO8601Format, of the URL methods and
// of formatted(_:) are pearOS's (in ours/port/swift).

public protocol FormatStyle<FormatInput, FormatOutput> : Codable, Hashable {

    /// The type of data to format.
    associatedtype FormatInput

    /// The type of the formatted data.
    associatedtype FormatOutput

    /// Creates a `FormatOutput` instance from `value`.
    func format(_ value: FormatInput) -> FormatOutput

    /// If the format allows selecting a locale, returns a copy of this format with the new locale set. Default implementation returns an unmodified self.
    func locale(_ locale: Locale) -> Self
}

extension FormatStyle {
    public func locale(_ locale: Locale) -> Self {
        return self
    }
}

extension Locale {

    /// An ISO 15924 script code, such as "Latn". Case-insensitive.
    public struct Script : Hashable, Codable, ExpressibleByStringLiteral {
        public init(stringLiteral value: String) {
            self.init(value)
        }

        public init(_ identifier: String) {
            _identifier = identifier
        }

        internal var _identifier: String

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(_identifier.lowercased())
        }

        public static func == (lhs: Script, rhs: Script) -> Bool {
            lhs._identifier.lowercased() == rhs._identifier.lowercased()
        }

        public init(from decoder: Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    /// An ISO 3166 or UN M.49 region code, such as "US". Case-insensitive.
    public struct Region : Hashable, Codable, ExpressibleByStringLiteral {
        public init(stringLiteral value: String) {
            self.init(value)
        }

        public init(_ identifier: String) {
            _identifier = identifier
        }

        internal var _identifier: String

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(_identifier.lowercased())
        }

        public static func == (lhs: Region, rhs: Region) -> Bool {
            lhs._identifier.lowercased() == rhs._identifier.lowercased()
        }

        public init(from decoder: Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Language : Hashable, Codable {
        public struct Components : Hashable, Codable {
            public var languageCode: Locale.LanguageCode?
            public var script: Locale.Script?
            public var region: Locale.Region?

            public init(languageCode: Locale.LanguageCode? = nil, script: Locale.Script? = nil, region: Locale.Region? = nil) {
                self.languageCode = languageCode
                self.script = script
                self.region = region
            }
        }

        internal var components: Components

        public init(components: Language.Components) {
            self.components = components
        }

        public init(languageCode: Locale.LanguageCode? = nil, script: Locale.Script? = nil, region: Locale.Region? = nil) {
            components = Components(languageCode: languageCode, script: script, region: region)
        }

        public var languageCode: Locale.LanguageCode? { components.languageCode }
        public var region: Locale.Region? { components.region }
    }

    public struct LanguageCode : Hashable, Codable, ExpressibleByStringLiteral {
        public init(stringLiteral value: String) {
            self.init(value)
        }

        /// Creates a `LanguageCode` type
        /// - Parameter identifier: A two-letter or three-letter ISO 639 code, or a language code of your choice if using a custom language, such as "en" for English. Case-insensitive.
        public init(_ identifier: String) {
            _identifier = identifier
            _normalizedIdentifier = identifier.lowercased()
        }

        internal var _identifier: String
        internal var _normalizedIdentifier: String

        public var debugDescription: String {
            _normalizedIdentifier
        }

        /// A two-letter or three-letter code supported by ISO 639, or a language code of your choice if using a custom language.
        public var identifier: String {
            get {
                _identifier
            }
            set {
                _normalizedIdentifier = newValue.lowercased()
                _identifier = newValue
            }
        }

        /// The `und` code: used in cases where the language has not been identified
        public static let unidentified: LanguageCode = LanguageCode("und")

        /// The `mis` code: represents languages that have not been included in the ISO standard yet
        public static let uncoded: LanguageCode = LanguageCode("mis")

        /// The `mul` code: represents the language of some content when there are more than one languages
        public static let multiple: LanguageCode = LanguageCode("mul")

        /// The `zxx` code: used in cases when the content is not in any particular languages, such as images, symbols, etc.
        public static let unavailable: LanguageCode = LanguageCode("zxx")

        public func hash(into hasher: inout Hasher) {
            hasher.combine(_normalizedIdentifier)
        }

        public static func == (lhs: LanguageCode, rhs: LanguageCode) -> Bool {
            return lhs._normalizedIdentifier == rhs._normalizedIdentifier
        }

        // Codable conformance
        enum CodingKeys: CodingKey {
            case _normalizedIdentifier
            case _identifier
        }

        public init(from decoder: Decoder) throws {
            do {
                _identifier = try decoder.singleValueContainer().decode(String.self)
                _normalizedIdentifier = _identifier.lowercased()
            } catch {
                // backward compatibility: we used to encode both _identifier and _normalizedIdentifier. Fall back to this if there's not a matched single value container
                let container = try decoder.container(keyedBy: CodingKeys.self)
                _normalizedIdentifier = try container.decode(String.self, forKey: ._normalizedIdentifier)
                _identifier = try container.decode(String.self, forKey: ._identifier)
            }
        }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }
}

extension URL {
    public enum DirectoryHint {
        /// Specifies that the `URL` does reference a directory
        case isDirectory
        /// Specifies that the `URL` does **not** reference a directory
        case notDirectory
        /// Specifies that `URL` should check with the file system to determine whether it references a directory
        case checkFileSystem
        /// Specifies that `URL` should infer whether it references a directory based on whether it has a trailing slash
        case inferFromPath
    }
}

extension Date {
    /// Options for generating and parsing string representations of dates following the ISO 8601 standard.
    public struct ISO8601FormatStyle : Codable, Hashable {
        public enum TimeZoneSeparator : String, Codable {
            case colon = ":"
            case omitted = ""
        }

        public enum DateSeparator : String, Codable {
            case dash = "-"
            case omitted = ""
        }

        public enum TimeSeparator : String, Codable {
            case colon = ":"
            case omitted = ""
        }

        public enum DateTimeSeparator : String, Codable {
            case space = " "
            case standard = "'T'"
        }

        public private(set) var timeSeparator: TimeSeparator
        public private(set) var includingFractionalSeconds: Bool
        public private(set) var timeZoneSeparator: TimeZoneSeparator
        public private(set) var dateSeparator: DateSeparator
        public private(set) var dateTimeSeparator: DateTimeSeparator
        /// The time zone to use to create and parse date representations.
        public var timeZone: TimeZone

        // The default is the format of RFC 3339 with no fractional seconds: "yyyy'-'MM'-'dd'T'HH':'mm':'ss'Z'"
        public init(dateSeparator: DateSeparator = .dash, dateTimeSeparator: DateTimeSeparator = .standard, timeSeparator: TimeSeparator = .colon, timeZoneSeparator: TimeZoneSeparator = .omitted, includingFractionalSeconds: Bool = false, timeZone: TimeZone = TimeZone(secondsFromGMT: 0)!) {
            self.dateSeparator = dateSeparator
            self.dateTimeSeparator = dateTimeSeparator
            self.timeSeparator = timeSeparator
            self.timeZoneSeparator = timeZoneSeparator
            self.includingFractionalSeconds = includingFractionalSeconds
            self.timeZone = timeZone
        }
    }
}
