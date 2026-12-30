// SPDX-License-Identifier: BSD-2-Clause
// Foundation API newer than the 5.3 overlay, as system libraries import it (measure: what an application's images
// need).  Declarations taken from swift-foundation are in upstream/swift-foundation.

extension Date {
    public static var now: Date { Date() }

    public func formatted<F: FormatStyle>(_ format: F) -> F.FormatOutput where F.FormatInput == Date {
        format.format(self)
    }

    public func ISO8601Format(_ style: ISO8601FormatStyle = .init()) -> String {
        style.format(self)
    }
}

extension Date.ISO8601FormatStyle: FormatStyle {
    public func format(_ value: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: value)
        func digits(_ number: Int, _ width: Int) -> String {
            let text = String(number)
            return String(repeating: "0", count: max(0, width - text.count)) + text
        }
        var result = digits(c.year!, 4) + dateSeparator.rawValue + digits(c.month!, 2) + dateSeparator.rawValue + digits(c.day!, 2)
        result += dateTimeSeparator == .space ? " " : "T"
        result += digits(c.hour!, 2) + timeSeparator.rawValue + digits(c.minute!, 2) + timeSeparator.rawValue + digits(c.second!, 2)
        if includingFractionalSeconds {
            result += "." + digits(c.nanosecond! / 1_000_000, 3)
        }
        let offset = timeZone.secondsFromGMT(for: value)
        if offset == 0 {
            result += "Z"
        } else {
            let magnitude = abs(offset)
            result += (offset < 0 ? "-" : "+") + digits(magnitude / 3600, 2) + timeZoneSeparator.rawValue + digits(magnitude / 60 % 60, 2)
        }
        return result
    }
}

extension URL {
    public init(filePath path: String, directoryHint: DirectoryHint = .inferFromPath, relativeTo base: URL? = nil) {
        let isDirectory: Bool
        switch directoryHint {
        case .isDirectory: isDirectory = true
        case .notDirectory: isDirectory = false
        case .inferFromPath: isDirectory = path.hasSuffix("/")
        case .checkFileSystem:
            // a symbolic link to a directory does not count (/tmp on macOS)
            let full = path.hasPrefix("/") || base == nil ? path : base!.appendingPathComponent(path).path
            isDirectory = (try? FileManager.default.attributesOfItem(atPath: full))?[.type] as? FileAttributeType == .typeDirectory
        }
        self.init(fileURLWithPath: path, isDirectory: isDirectory, relativeTo: base)
    }

    /// The path as it is in the URL: unlike `path` it keeps a trailing slash.
    public func path(percentEncoded: Bool = true) -> String {
        guard let components = URLComponents(url: self, resolvingAgainstBaseURL: true) else { return "" }
        return percentEncoded ? components.percentEncodedPath : components.path
    }
}

extension String {
    public func data(using encoding: String.Encoding, allowLossyConversion: Bool = false) -> Data? {
        (self as NSString).data(using: encoding.rawValue, allowLossyConversion: allowLossyConversion)
    }
}

public protocol _FormatSpecifiable: Equatable {
    associatedtype _Arg: CVarArg
    var _arg: _Arg { get }
    var _specifier: String { get }
}

extension Int: _FormatSpecifiable {
    public var _arg: Int { self }
    public var _specifier: String { "%lld" }
}
extension Int32: _FormatSpecifiable {
    public var _arg: Int32 { self }
    public var _specifier: String { "%d" }
}
extension Int64: _FormatSpecifiable {
    public var _arg: Int64 { self }
    public var _specifier: String { "%lld" }
}
extension UInt: _FormatSpecifiable {
    public var _arg: UInt { self }
    public var _specifier: String { "%llu" }
}
extension Double: _FormatSpecifiable {
    public var _arg: Double { self }
    public var _specifier: String { "%lf" }
}
extension Float: _FormatSpecifiable {
    public var _arg: Float { self }
    public var _specifier: String { "%f" }
}

extension String {
    /// The key of a localized string (the literal with a format specifier for each interpolation) and its arguments.
    public struct LocalizationValue: Equatable, ExpressibleByStringInterpolation {
        internal var key: String
        internal var arguments: [CVarArg]

        public init(_ value: String) {
            key = value
            arguments = []
        }

        public init(stringLiteral value: String) {
            self.init(value)
        }

        public init(stringInterpolation: StringInterpolation) {
            key = stringInterpolation.key
            arguments = stringInterpolation.arguments
        }

        public static func == (lhs: LocalizationValue, rhs: LocalizationValue) -> Bool {
            lhs.key == rhs.key && String(format: lhs.key, arguments: lhs.arguments) == String(format: rhs.key, arguments: rhs.arguments)
        }

        public struct StringInterpolation: StringInterpolationProtocol {
            internal var key = ""
            internal var arguments: [CVarArg] = []

            public init(literalCapacity: Int, interpolationCount: Int) {
                key.reserveCapacity(literalCapacity + 2 * interpolationCount)
            }

            public mutating func appendLiteral(_ literal: String) {
                key += literal.replacingOccurrences(of: "%", with: "%%")
            }

            public mutating func appendInterpolation(_ string: String) {
                key += "%@"
                arguments.append(string as NSString)
            }

            public mutating func appendInterpolation<T: _FormatSpecifiable>(_ value: T, specifier: String) {
                key += specifier
                arguments.append(value._arg)
            }
        }
    }

    public init(localized keyAndValue: String.LocalizationValue, table: String? = nil, bundle: Bundle? = nil,
                locale: Locale = .current, comment: StaticString? = nil) {
        let format = (bundle ?? Bundle.main).localizedString(forKey: keyAndValue.key, value: keyAndValue.key, table: table)
        // a key without arguments is taken as it is: a lone % in it is text
        self = keyAndValue.arguments.isEmpty ? format.replacingOccurrences(of: "%%", with: "%")
            : String(format: format, locale: locale, arguments: keyAndValue.arguments)
    }
}

// ICU's likely subtags: "zh-TW" is "zh_Hant_TW"
@_silgen_name("uloc_addLikelySubtags")
private func addLikelySubtags(_ locale: UnsafePointer<CChar>, _ result: UnsafeMutablePointer<CChar>, _ capacity: Int32,
                              _ error: UnsafeMutablePointer<Int32>) -> Int32

private func maximal(_ identifier: String) -> String {
    var result = [CChar](repeating: 0, count: 160)
    var error: Int32 = 0
    let length = identifier.withCString { addLikelySubtags($0, &result, Int32(result.count), &error) }
    return error > 0 || length <= 0 ? identifier : String(cString: result)
}

extension Locale.Language.Components {
    internal var identifier: String {
        [languageCode?.identifier ?? "und", script?.identifier, region?.identifier].compactMap { $0 }.joined(separator: "_")
    }

    internal init(parsing identifier: String) {
        let parts = NSLocale.components(fromLocaleIdentifier: identifier)
        self.init(languageCode: parts[NSLocale.Key.languageCode.rawValue].map { Locale.LanguageCode($0) },
                  script: parts[NSLocale.Key.scriptCode.rawValue].map { Locale.Script($0) },
                  region: parts[NSLocale.Key.countryCode.rawValue].map { Locale.Region($0) })
    }
}

extension Locale.Language {
    /// The script named, else the one the language is most likely written in.
    public var script: Locale.Script? {
        components.script ?? Locale.Language.Components(parsing: maximal(components.identifier)).script
    }

    /// The same language once the likely script and region are filled in.
    public func isEquivalent(to language: Locale.Language) -> Bool {
        maximal(components.identifier).lowercased() == maximal(language.components.identifier).lowercased()
    }
}

extension Locale {
    public var language: Locale.Language {
        Locale.Language(components: Locale.Language.Components(parsing: identifier))
    }

    public init(languageComponents: Locale.Language.Components) {
        self.init(identifier: languageComponents.identifier)
    }

    public init(languageCode: Locale.LanguageCode? = nil, script: Locale.Script? = nil, languageRegion: Locale.Region? = nil) {
        self.init(languageComponents: Locale.Language.Components(languageCode: languageCode, script: script, region: languageRegion))
    }
}

extension Locale.Language {
    public init(identifier: String) {
        self.init(components: Locale.Language.Components(parsing: identifier))
    }

    public var maximalIdentifier: String {
        maximal(components.identifier).replacingOccurrences(of: "_", with: "-")
    }
}

extension Locale.Language.Components {
    public init(identifier: String) {
        self.init(parsing: identifier)
    }
}

extension Locale {
    /// The user's languages as locales.
    public static var preferredLocales: [Locale] {
        Locale.preferredLanguages.map { Locale(identifier: $0) }
    }
}

extension URL {
    private func part(_ percentEncoded: Bool, _ plain: KeyPath<URLComponents, String?>,
                      _ encoded: KeyPath<URLComponents, String?>) -> String? {
        URLComponents(url: self, resolvingAgainstBaseURL: true)?[keyPath: percentEncoded ? encoded : plain]
    }

    public func host(percentEncoded: Bool = true) -> String? { part(percentEncoded, \.host, \.percentEncodedHost) }
    public func user(percentEncoded: Bool = true) -> String? { part(percentEncoded, \.user, \.percentEncodedUser) }
    public func password(percentEncoded: Bool = true) -> String? { part(percentEncoded, \.password, \.percentEncodedPassword) }
    public func query(percentEncoded: Bool = true) -> String? { part(percentEncoded, \.query, \.percentEncodedQuery) }
    public func fragment(percentEncoded: Bool = true) -> String? { part(percentEncoded, \.fragment, \.percentEncodedFragment) }
}
