// SPDX-License-Identifier: BSD-2-Clause
// Foundation API newer than the 5.3 overlay, as system libraries import it (measure: what an application's images
// need).  Declarations taken from swift-foundation are in upstream/swift-foundation.

extension Date {
    public static var now: Date { Date() }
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
        /// What AttributedString(localized:) knows about each argument beyond its value.
        internal var kinds: [_PearArgument] = []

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
            kinds = stringInterpolation.kinds
        }

        public static func == (lhs: LocalizationValue, rhs: LocalizationValue) -> Bool {
            lhs.key == rhs.key && String(format: lhs.key, arguments: lhs.arguments) == String(format: rhs.key, arguments: rhs.arguments)
        }

        public struct StringInterpolation: StringInterpolationProtocol {
            internal var key = ""
            internal var arguments: [CVarArg] = []
            internal var kinds: [_PearArgument] = []

            internal mutating func append(_ specifier: String, _ argument: CVarArg, _ kind: _PearArgument = .plain) {
                key += specifier
                arguments.append(argument)
                kinds.append(kind)
            }

            public init(literalCapacity: Int, interpolationCount: Int) {
                key.reserveCapacity(literalCapacity + 2 * interpolationCount)
            }

            public mutating func appendLiteral(_ literal: String) {
                key += literal.replacingOccurrences(of: "%", with: "%%")
            }

            public mutating func appendInterpolation(_ string: String) {
                append("%@", string as NSString)
            }

            public mutating func appendInterpolation<T: _FormatSpecifiable>(_ value: T, specifier: String) {
                append(specifier, value._arg, _PearArgument(number: value._arg))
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

    public struct LocalizationOptions {
        /// Values to format with, in place of the ones interpolated into the key.
        public var replacements: [any CVarArg]?
        /// SPI (System Settings): the localization to read, in place of the one the process runs in.
        public var _localization: String?

        public init() {}
    }

    public init(localized keyAndValue: String.LocalizationValue, options: String.LocalizationOptions,
                table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) {
        var source = bundle ?? Bundle.main
        if let localization = options._localization, let path = source.path(forResource: localization, ofType: "lproj"),
           let localized = Bundle(path: path) {
            source = localized
        }
        let format = source.localizedString(forKey: keyAndValue.key, value: keyAndValue.key, table: table)
        let arguments = options.replacements ?? keyAndValue.arguments
        self = arguments.isEmpty ? format.replacingOccurrences(of: "%%", with: "%")
            : String(format: format, locale: locale, arguments: arguments)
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
