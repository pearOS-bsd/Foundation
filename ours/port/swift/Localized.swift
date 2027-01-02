// SPDX-License-Identifier: BSD-2-Clause
// Localized interpolation newer than Modern.swift: placeholders, attributed strings and format styles in a
// String.LocalizationValue, and AttributedString(localized:).  Behaviour observed on macOS 26.7.2: attributes of the
// text around an argument win over the argument's own, every run says the language (NSLanguage), numbers say their
// value, and a placeholder without a replacement formats as zero.

internal enum _PearArgument {
    case plain
    case number(AttributeScopes.FoundationAttributes.LocalizedStringArgumentAttributes.LocalizedNumericArgumentAttribute.Value)
    case attributed(AttributedString, AttributedString.InterpolationOptions)

    init(number: Any) {
        switch number {
        case let v as Int: self = .number(.int(Int64(v)))
        case let v as Int8: self = .number(.int(Int64(v)))
        case let v as Int16: self = .number(.int(Int64(v)))
        case let v as Int32: self = .number(.int(Int64(v)))
        case let v as Int64: self = .number(.int(v))
        case let v as UInt: self = .number(.uint(UInt64(v)))
        case let v as UInt8: self = .number(.uint(UInt64(v)))
        case let v as UInt16: self = .number(.uint(UInt64(v)))
        case let v as UInt32: self = .number(.uint(UInt64(v)))
        case let v as UInt64: self = .number(.uint(v))
        case let v as Double: self = .number(.double(v))
        case let v as Float: self = .number(.double(Double(v)))
        default: self = .plain
        }
    }
}

extension AttributedString {
    public struct FormattingOptions: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let applyReplacementIndexAttribute = FormattingOptions(rawValue: 1)
    }

    public struct InterpolationOptions: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let insertAttributesWithoutMerging = InterpolationOptions(rawValue: 1)
    }
}

extension String.LocalizationValue {
    public enum Placeholder: Codable, Hashable, Sendable {
        case int
        case uint
        case float
        case double
        case object
    }
}

extension String.LocalizationValue.StringInterpolation {
    public mutating func appendInterpolation(placeholder: String.LocalizationValue.Placeholder, specifier: String) {
        switch placeholder {
        case .int: append(specifier, Int(0))
        case .uint: append(specifier, UInt(0))
        case .float: append(specifier, Float(0))
        case .double: append(specifier, Double(0))
        case .object: append(specifier, Int(0))
        }
    }

    public mutating func appendInterpolation(_ attrStr: AttributedString,
                                             options: AttributedString.InterpolationOptions = []) {
        append("%@", String(attrStr.characters) as NSString, .attributed(attrStr, options))
    }

    public mutating func appendInterpolation<Subject: NSObject>(_ subject: Subject) {
        append("%@", subject)
    }

    public mutating func appendInterpolation<T: CustomLocalizedStringResourceConvertible>(_ value: T) {
        append("%@", String(localized: value.localizedStringResource) as NSString)
    }

    @preconcurrency
    public mutating func appendInterpolation<T, F>(_ value: T, format: F)
        where T: Sendable, T == F.FormatInput, F: Foundation.FormatStyle, F: Sendable, F.FormatOutput: StringProtocol {
        append("%@", String(format.format(value)) as NSString)
    }

    @preconcurrency
    public mutating func appendInterpolation<T, F>(_ value: T, format: F)
        where T: Sendable, T == F.FormatInput, F: Foundation.FormatStyle, F: Sendable, F.FormatOutput: AttributedStringProtocol {
        appendInterpolation(AttributedString(format.format(value)))
    }
}

extension String {
    public init(localized key: StaticString, defaultValue: String.LocalizationValue, table: String? = nil,
                bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) {
        self = String(localized: key, defaultValue: defaultValue, options: String.LocalizationOptions(), table: table,
                      bundle: bundle, locale: locale, comment: comment)
    }

    public init(localized key: StaticString, defaultValue: String.LocalizationValue, options: String.LocalizationOptions,
                table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) {
        let missing = "\u{1}"
        let found = (bundle ?? Bundle.main).localizedString(forKey: "\(key)", value: missing, table: table)
        let format = found == missing ? defaultValue.key : found
        let arguments = options.replacements ?? defaultValue.arguments
        self = arguments.isEmpty ? format.replacingOccurrences(of: "%%", with: "%")
            : String(format: format, locale: locale, arguments: arguments)
    }
}

/// `format` with its arguments, as attributed text: the format's Markdown first, then each argument in its place.
private func _pearLocalized(format: String, value: String.LocalizationValue, options: AttributedString.FormattingOptions,
                            bundle: Bundle, locale: Locale?) -> AttributedString {
    // each specifier becomes one private use character, which Markdown passes through
    var text = ""
    var specifiers: [(index: Int, specifier: String)] = []
    var next = 0
    var rest = Substring(format)
    while let percent = rest.firstIndex(of: "%") {
        text += rest[..<percent]
        var end = rest.index(after: percent)
        if end < rest.endIndex && rest[end] == "%" {
            text += "%"
            rest = rest[rest.index(after: end)...]
            continue
        }
        while end < rest.endIndex && !"diouxXeEfFgGaAcCsSpn@".contains(rest[end]) { end = rest.index(after: end) }
        guard end < rest.endIndex else {
            rest = rest[percent...]
            break
        }
        var specifier = String(rest[percent...end])
        var index = next
        if let dollar = specifier.firstIndex(of: "$"), let n = Int(specifier[specifier.index(after: specifier.startIndex)..<dollar]) {
            index = n - 1
            specifier = "%" + specifier[specifier.index(after: dollar)...]
        }
        next += 1
        if index >= 0 && index < value.arguments.count {
            text.unicodeScalars.append(Unicode.Scalar(0xF0000 + specifiers.count)!)
            specifiers.append((index, specifier))
        } else {
            text += specifier
        }
        rest = rest[rest.index(after: end)...]
    }
    text += rest

    let parsing = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace,
                                                          failurePolicy: .returnPartiallyParsedIfPossible)
    var result = (try? AttributedString(markdown: text, options: parsing)) ?? AttributedString(text)
    for (n, entry) in specifiers.enumerated() {
        let token = String(Character(Unicode.Scalar(0xF0000 + n)!))
        guard let range = result.range(of: token) else { continue }
        let around = result[range].runs.first?.attributes ?? AttributeContainer()
        var kind = _PearArgument.plain
        if entry.index < value.kinds.count { kind = value.kinds[entry.index] }
        var piece: AttributedString
        if case .attributed(let source, let how) = kind {
            piece = source
            if !how.contains(.insertAttributesWithoutMerging) { piece.mergeAttributes(around) }
        } else {
            let formatted = String(format: entry.specifier, locale: locale ?? .current,
                                   arguments: [value.arguments[entry.index]])
            piece = AttributedString(formatted, attributes: around)
            if case .number(let number) = kind { piece.localizedNumericArgument = number }
        }
        if options.contains(.applyReplacementIndexAttribute) { piece.replacementIndex = entry.index + 1 }
        result.replaceSubrange(range, with: piece)
    }
    result.languageIdentifier = bundle.preferredLocalizations.first ?? "en"
    return result
}

extension AttributedString {
    @_disfavoredOverload
    public init(localized keyAndValue: String.LocalizationValue, options: FormattingOptions = [], table: String? = nil,
                bundle: Bundle? = nil, locale: Locale? = nil, comment: StaticString? = nil) {
        let source = bundle ?? Bundle.main
        let format = source.localizedString(forKey: keyAndValue.key, value: keyAndValue.key, table: table)
        self = _pearLocalized(format: format, value: keyAndValue, options: options, bundle: source, locale: locale)
    }

    @_disfavoredOverload
    public init(localized key: StaticString, defaultValue: String.LocalizationValue, options: FormattingOptions = [],
                table: String? = nil, bundle: Bundle? = nil, locale: Locale? = nil, comment: StaticString? = nil) {
        let source = bundle ?? Bundle.main
        let missing = "\u{1}"
        let found = source.localizedString(forKey: "\(key)", value: missing, table: table)
        self = _pearLocalized(format: found == missing ? defaultValue.key : found, value: defaultValue, options: options,
                              bundle: source, locale: locale)
    }

    internal init(localized key: String, value: String.LocalizationValue, resource: LocalizedStringResource) {
        let source = resource._bundleObject
        let format = source.localizedString(forKey: key, value: value.key, table: resource.table)
        self = _pearLocalized(format: format, value: value, options: [], bundle: source, locale: resource.locale)
    }

    public init<S: AttributeScope>(localized keyAndValue: String.LocalizationValue, options: FormattingOptions = [],
                                   table: String? = nil, bundle: Bundle? = nil, locale: Locale? = nil,
                                   comment: StaticString? = nil, including scope: KeyPath<AttributeScopes, S.Type>) {
        self.init(localized: keyAndValue, options: options, table: table, bundle: bundle, locale: locale, comment: comment)
    }
}
