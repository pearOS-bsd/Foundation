// pearOS: LocalizedStringResource, a string to be localized later (declarations as in macOS's swiftinterface).
// The encoded form is our own: what macOS writes has not been compared.

public struct LocalizedStringResource: Equatable, Codable, CustomLocalizedStringResourceConvertible, ExpressibleByStringInterpolation {
    public enum BundleDescription: @unchecked Sendable {
        case main
        case forClass(AnyClass)
        case atURL(URL)
    }

    public let key: String
    public let defaultValue: String.LocalizationValue
    public let table: String?
    public var locale: Locale
    private var _bundle: BundleDescription

    public var bundle: BundleDescription { _bundle }

    public init(_ keyAndValue: String.LocalizationValue, table: String? = nil, locale: Locale = .current,
                bundle: BundleDescription = .main, comment: StaticString? = nil) {
        self.key = keyAndValue.key
        self.defaultValue = keyAndValue
        self.table = table
        self.locale = locale
        self._bundle = bundle
    }

    public init(_ key: StaticString, defaultValue: String.LocalizationValue, table: String? = nil,
                locale: Locale = .current, bundle: BundleDescription = .main, comment: StaticString? = nil) {
        self.key = "\(key)"
        self.defaultValue = defaultValue
        self.table = table
        self.locale = locale
        self._bundle = bundle
    }

    public init(stringLiteral value: String) {
        self.init(String.LocalizationValue(value))
    }

    public init(stringInterpolation: String.LocalizationValue.StringInterpolation) {
        self.init(String.LocalizationValue(stringInterpolation: stringInterpolation))
    }

    public var localizedStringResource: LocalizedStringResource { self }

    private enum CodingKeys: String, CodingKey {
        case key, table, locale, bundleURL
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(key, forKey: .key)
        try container.encodeIfPresent(table, forKey: .table)
        try container.encode(locale.identifier, forKey: .locale)
        try container.encodeIfPresent(_bundleObject.bundleURL, forKey: .bundleURL)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let key = try container.decode(String.self, forKey: .key)
        self.init(String.LocalizationValue(key),
                  table: try container.decodeIfPresent(String.self, forKey: .table),
                  locale: Locale(identifier: try container.decode(String.self, forKey: .locale)),
                  bundle: try container.decodeIfPresent(URL.self, forKey: .bundleURL).map { .atURL($0) } ?? .main)
    }

    public static func == (lhs: LocalizedStringResource, rhs: LocalizedStringResource) -> Bool {
        lhs.key == rhs.key && lhs.defaultValue == rhs.defaultValue && lhs.table == rhs.table && lhs.locale == rhs.locale
    }

    internal var _bundleObject: Bundle {
        switch _bundle {
        case .main: return Bundle.main
        case .forClass(let cls): return Bundle(for: cls)
        case .atURL(let url): return Bundle(url: url) ?? Bundle.main
        }
    }

    fileprivate var _localized: String {
        let format = _bundleObject.localizedString(forKey: key, value: defaultValue.key, table: table)
        return defaultValue.arguments.isEmpty ? format.replacingOccurrences(of: "%%", with: "%")
            : String(format: format, locale: locale, arguments: defaultValue.arguments)
    }
}

public protocol CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { get }
}

extension String {
    @_disfavoredOverload
    public init(localized resource: LocalizedStringResource) {
        self = resource._localized
    }
}

extension AttributedString {
    @_disfavoredOverload
    public init(localized resource: LocalizedStringResource) {
        self.init(localized: resource.key, value: resource.defaultValue, resource: resource)
    }

    public init<S: AttributeScope>(localized resource: LocalizedStringResource, including scope: KeyPath<AttributeScopes, S.Type>) {
        self.init(localized: resource)
    }
}
