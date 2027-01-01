// pearOS: Markdown in AttributedString and what it brings along (PresentationIntent, MarkdownSourcePosition).
// macOS's API; the values, coded forms and rules are those observed on macOS 26.7.2.  The parsing itself is
// ours/port/src/PearMarkdown.m (libcmark-gfm), reached through NSAttributedString.

// MARK: PresentationIntent

public struct PresentationIntent: Hashable, Codable, CustomDebugStringConvertible, Sendable {
    public enum Kind: Hashable, Codable, CustomDebugStringConvertible, Sendable {
        case paragraph
        case header(level: Int)
        case orderedList
        case unorderedList
        case listItem(ordinal: Int)
        case codeBlock(languageHint: String?)
        case blockQuote
        case thematicBreak
        case table(columns: [TableColumn])
        case tableHeaderRow
        case tableRow(rowIndex: Int)
        case tableCell(columnIndex: Int)

        public var debugDescription: String {
            switch self {
            case .paragraph: return "paragraph"
            case .header(let level): return "header \(level)"
            case .orderedList: return "orderedList"
            case .unorderedList: return "unorderedList"
            case .listItem(let ordinal): return "listItem \(ordinal)"
            case .codeBlock(let hint): return "codeBlock '\(hint ?? "<none>")'"
            case .blockQuote: return "blockQuote"
            case .thematicBreak: return "thematicBreak"
            case .table(let columns): return "table \(columns)"
            case .tableHeaderRow: return "tableHeaderRow"
            case .tableRow(let row): return "tableRow \(row)"
            case .tableCell(let column): return "tableCell \(column)"
            }
        }

        // coded as the case's name followed by its value
        private static let names = ["paragraph", "header", "orderedList", "unorderedList", "listItem", "codeBlock",
                                    "blockQuote", "thematicBreak", "table", "tableHeaderRow", "tableRow", "tableCell"]

        public init(from decoder: any Decoder) throws {
            var c = try decoder.unkeyedContainer()
            switch try c.decode(String.self) {
            case "paragraph": self = .paragraph
            case "header": self = .header(level: try c.decode(Int.self))
            case "orderedList": self = .orderedList
            case "unorderedList": self = .unorderedList
            case "listItem": self = .listItem(ordinal: try c.decode(Int.self))
            case "codeBlock": self = .codeBlock(languageHint: try c.decodeNil() ? nil : try c.decode(String.self))
            case "blockQuote": self = .blockQuote
            case "thematicBreak": self = .thematicBreak
            case "table": self = .table(columns: try c.decode([TableColumn].self))
            case "tableHeaderRow": self = .tableHeaderRow
            case "tableRow": self = .tableRow(rowIndex: try c.decode(Int.self))
            case "tableCell": self = .tableCell(columnIndex: try c.decode(Int.self))
            default: throw CocoaError(.coderReadCorrupt)
            }
        }

        fileprivate var number: Int {
            switch self {
            case .paragraph: return 0
            case .header: return 1
            case .orderedList: return 2
            case .unorderedList: return 3
            case .listItem: return 4
            case .codeBlock: return 5
            case .blockQuote: return 6
            case .thematicBreak: return 7
            case .table: return 8
            case .tableHeaderRow: return 9
            case .tableRow: return 10
            case .tableCell: return 11
            }
        }

        public func encode(to encoder: any Encoder) throws {
            var c = encoder.unkeyedContainer()
            try c.encode(Self.names[number])
            switch self {
            case .header(let value), .listItem(let value), .tableRow(let value), .tableCell(let value): try c.encode(value)
            case .codeBlock(let hint): try c.encode(hint)
            case .table(let columns): try c.encode(columns)
            default: break
            }
        }
    }

    public struct TableColumn: Hashable, Codable, Sendable {
        public enum Alignment: Int, Hashable, Codable, Sendable {
            case left, center, right
        }

        public var alignment: Alignment
        public init(alignment: Alignment) { self.alignment = alignment }
    }

    public struct IntentType: Hashable, Codable, CustomDebugStringConvertible, Sendable {
        public var kind: Kind
        public var identity: Int
        public var debugDescription: String { "\(kind.debugDescription) (id \(identity))" }
    }

    /// from the innermost block outwards
    public var components: [IntentType]

    public var count: Int { components.count }
    public var debugDescription: String { "[\(components.map(\.debugDescription).joined(separator: ", "))]" }

    public init(_ kind: Kind, identity: Int, parent: PresentationIntent? = nil) {
        components = [IntentType(kind: kind, identity: identity)] + (parent?.components ?? [])
    }

    public init(types: [IntentType]) {
        components = types
    }

    public var indentationLevel: Int {
        components.filter {
            switch $0.kind {
            case .listItem, .blockQuote: return true
            default: return false
            }
        }.count
    }

    /// every block is inside one that may hold it, and the innermost one holds text
    public var isValid: Bool {
        var parent: Kind?
        var columns = 0
        for component in components.reversed() {
            let kind = component.kind
            switch (parent, kind) {
            case (.orderedList, .listItem), (.unorderedList, .listItem): break
            case (.orderedList, _), (.unorderedList, _), (.codeBlock, _), (.thematicBreak, _), (_, .listItem): return false
            case (.table, .tableHeaderRow), (.table, .tableRow): break
            case (.table, _), (_, .tableHeaderRow), (_, .tableRow): return false
            case (.tableHeaderRow, .tableCell(let c)), (.tableRow, .tableCell(let c)):
                if c < 0 || c >= columns { return false }
            case (.tableHeaderRow, _), (.tableRow, _), (_, .tableCell): return false
            default: break
            }
            if case .table(let c) = kind { columns = c.count }
            parent = kind
        }
        switch parent {
        case nil, .orderedList, .unorderedList, .table, .tableHeaderRow, .tableRow: return false
        default: return true
        }
    }
}

extension PresentationIntent: _ObjectiveCBridgeable {
    public func _bridgeToObjectiveC() -> __NSPresentationIntent {
        var result: __NSPresentationIntent?
        let maker = _markdownParser()
        for component in components.reversed() {
            var value = 0
            var hint: String?
            var alignments: [NSNumber]?
            switch component.kind {
            case .header(let n), .listItem(let n), .tableRow(let n), .tableCell(let n): value = n
            case .codeBlock(let h): hint = h
            case .table(let columns):
                value = columns.count
                alignments = columns.map { NSNumber(value: $0.alignment.rawValue) }
            default: break
            }
            result = maker.intent(kind: component.kind.number, identity: component.identity, value: value,
                                  languageHint: hint, alignments: alignments, parent: result)
        }
        // an intent of no blocks cannot be made: a paragraph stands for it
        return result ?? maker.intent(kind: 0, identity: 0, value: 0, languageHint: nil, alignments: nil, parent: nil)
    }

    private init(_ source: __NSPresentationIntent) {
        components = []
        var next: __NSPresentationIntent? = source
        while let i = next {
            let kind: Kind
            switch i.intentKind.rawValue {
            case 1: kind = .header(level: i.headerLevel)
            case 2: kind = .orderedList
            case 3: kind = .unorderedList
            case 4: kind = .listItem(ordinal: i.ordinal)
            case 5: kind = .codeBlock(languageHint: i.languageHint)
            case 6: kind = .blockQuote
            case 7: kind = .thematicBreak
            case 8: kind = .table(columns: (i.columnAlignments ?? []).map { TableColumn(alignment: TableColumn.Alignment(rawValue: $0.intValue) ?? .left) })
            case 9: kind = .tableHeaderRow
            case 10: kind = .tableRow(rowIndex: i.row)
            case 11: kind = .tableCell(columnIndex: i.column)
            default: kind = .paragraph
            }
            components.append(IntentType(kind: kind, identity: i.identity))
            next = i.parent
        }
    }

    public static func _forceBridgeFromObjectiveC(_ source: __NSPresentationIntent, result: inout PresentationIntent?) {
        result = PresentationIntent(source)
    }

    public static func _conditionallyBridgeFromObjectiveC(_ source: __NSPresentationIntent, result: inout PresentationIntent?) -> Bool {
        result = PresentationIntent(source)
        return true
    }

    public static func _unconditionallyBridgeFromObjectiveC(_ source: __NSPresentationIntent?) -> PresentationIntent {
        source.map { PresentationIntent($0) } ?? PresentationIntent(types: [])
    }
}

// MARK: options and positions

extension AttributedString {
    public struct MarkdownParsingOptions: Sendable {
        public enum FailurePolicy: Int, Sendable {
            case throwError, returnPartiallyParsedIfPossible
        }
        public enum InterpretedSyntax: Int, Sendable {
            case full, inlineOnly, inlineOnlyPreservingWhitespace
        }

        public var allowsExtendedAttributes: Bool
        public var interpretedSyntax: InterpretedSyntax
        public var failurePolicy: FailurePolicy
        public var languageCode: String?
        public var appliesSourcePositionAttributes: Bool

        public init(allowsExtendedAttributes: Bool = false, interpretedSyntax: InterpretedSyntax = .full,
                    failurePolicy: FailurePolicy = .throwError, languageCode: String? = nil) {
            self.init(allowsExtendedAttributes: allowsExtendedAttributes, interpretedSyntax: interpretedSyntax,
                      failurePolicy: failurePolicy, languageCode: languageCode, appliesSourcePositionAttributes: false)
        }

        public init(allowsExtendedAttributes: Bool = false, interpretedSyntax: InterpretedSyntax = .full,
                    failurePolicy: FailurePolicy = .throwError, languageCode: String? = nil,
                    appliesSourcePositionAttributes: Bool = false) {
            self.allowsExtendedAttributes = allowsExtendedAttributes
            self.interpretedSyntax = interpretedSyntax
            self.failurePolicy = failurePolicy
            self.languageCode = languageCode
            self.appliesSourcePositionAttributes = appliesSourcePositionAttributes
        }
    }

    public struct MarkdownSourcePosition: Hashable, Codable, Sendable {
        public let startLine: Int
        public let startColumn: Int
        public let endLine: Int
        public let endColumn: Int

        /// where the code points at the two columns are in the parsed text
        fileprivate struct Offsets: Hashable, Codable, Sendable {
            var utf8: Int
            var utf8NextCodePoint: Int
            var utf16: Int
            var utf16CurrentCodePointLength: Int
        }
        fileprivate var startOffsets: Offsets?
        fileprivate var endOffsets: Offsets?

        public init(startLine: Int, startColumn: Int, endLine: Int, endColumn: Int) {
            self.startLine = startLine
            self.startColumn = startColumn
            self.endLine = endLine
            self.endColumn = endColumn
        }

        /// the offsets of the code point that contains the byte at this line and column (1-based, UTF-8)
        private static func offsets(line: Int, column: Int, in source: some StringProtocol) -> Offsets? {
            var at = (line: 1, column: 1, utf8: 0, utf16: 0)
            for scalar in source.unicodeScalars {
                let length = UTF8.width(scalar)
                if at.line == line, column >= at.column, column < at.column + length {
                    // a column inside a code point names its last byte
                    let byte = at.utf8 + column - at.column
                    let first = column == at.column
                    return Offsets(utf8: byte, utf8NextCodePoint: first ? at.utf8 + length : byte + 1,
                                   utf16: at.utf16, utf16CurrentCodePointLength: UTF16.width(scalar))
                }
                at.utf8 += length
                at.utf16 += UTF16.width(scalar)
                if scalar == "\n" {
                    at.line += 1
                    at.column = 1
                } else {
                    at.column += length
                }
            }
            return nil
        }

        fileprivate func locating(in source: some StringProtocol) -> Self {
            var copy = self
            copy.startOffsets = Self.offsets(line: startLine, column: startColumn, in: source)
            copy.endOffsets = Self.offsets(line: endLine, column: endColumn, in: source)
            return copy
        }

        fileprivate func range(in source: some StringProtocol) -> Range<String.Index>? {
            let found = locating(in: source)
            guard let start = found.startOffsets, let end = found.endOffsets else { return nil }
            let utf8 = source.utf8
            guard let a = utf8.index(utf8.startIndex, offsetBy: start.utf8, limitedBy: utf8.endIndex),
                  let b = utf8.index(utf8.startIndex, offsetBy: end.utf8NextCodePoint, limitedBy: utf8.endIndex),
                  a <= b else { return nil }
            return a ..< b
        }
    }
}

extension Range where Bound == String.Index {
    public init?<S: StringProtocol>(_ markdownSourcePosition: AttributedString.MarkdownSourcePosition, in target: S) {
        guard let range = markdownSourcePosition.range(in: target) else { return nil }
        self = range
    }
}

extension NSRange {
    public init?<S: StringProtocol>(_ markdownSourcePosition: AttributedString.MarkdownSourcePosition, in target: S) {
        let found = markdownSourcePosition.locating(in: target)
        guard let start = found.startOffsets, let end = found.endOffsets else { return nil }
        // as macOS: the length is that of the last code point
        self.init(location: start.utf16, length: end.utf16CurrentCodePointLength)
    }
}

extension AttributedString.MarkdownParsingOptions: _ObjectiveCBridgeable {
    public func _bridgeToObjectiveC() -> __NSAttributedStringMarkdownParsingOptions {
        let o = __NSAttributedStringMarkdownParsingOptions()
        o.allowsExtendedAttributes = allowsExtendedAttributes
        o.interpretedSyntax = .init(rawValue: interpretedSyntax.rawValue)!
        o.failurePolicy = .init(rawValue: failurePolicy.rawValue)!
        o.languageCode = languageCode
        o.appliesSourcePositionAttributes = appliesSourcePositionAttributes
        return o
    }

    private init(_ o: __NSAttributedStringMarkdownParsingOptions) {
        self.init(allowsExtendedAttributes: o.allowsExtendedAttributes,
                  interpretedSyntax: InterpretedSyntax(rawValue: o.interpretedSyntax.rawValue) ?? .full,
                  failurePolicy: FailurePolicy(rawValue: o.failurePolicy.rawValue) ?? .throwError,
                  languageCode: o.languageCode, appliesSourcePositionAttributes: o.appliesSourcePositionAttributes)
    }

    public static func _forceBridgeFromObjectiveC(_ x: __NSAttributedStringMarkdownParsingOptions, result: inout Self?) {
        result = Self(x)
    }

    public static func _conditionallyBridgeFromObjectiveC(_ x: __NSAttributedStringMarkdownParsingOptions, result: inout Self?) -> Bool {
        result = Self(x)
        return true
    }

    public static func _unconditionallyBridgeFromObjectiveC(_ source: __NSAttributedStringMarkdownParsingOptions?) -> Self {
        source.map { Self($0) } ?? Self()
    }
}

extension AttributedString.MarkdownSourcePosition: _ObjectiveCBridgeable {
    public func _bridgeToObjectiveC() -> __NSAttributedStringMarkdownSourcePosition {
        __NSAttributedStringMarkdownSourcePosition(startLine: startLine, startColumn: startColumn, endLine: endLine, endColumn: endColumn)
    }

    private init(_ p: __NSAttributedStringMarkdownSourcePosition) {
        self.init(startLine: p.startLine, startColumn: p.startColumn, endLine: p.endLine, endColumn: p.endColumn)
    }

    public static func _forceBridgeFromObjectiveC(_ x: __NSAttributedStringMarkdownSourcePosition, result: inout Self?) {
        result = Self(x)
    }

    public static func _conditionallyBridgeFromObjectiveC(_ x: __NSAttributedStringMarkdownSourcePosition, result: inout Self?) -> Bool {
        result = Self(x)
        return true
    }

    public static func _unconditionallyBridgeFromObjectiveC(_ source: __NSAttributedStringMarkdownSourcePosition?) -> Self {
        source.map { Self($0) } ?? Self(startLine: 0, startColumn: 0, endLine: 0, endColumn: 0)
    }
}

// MARK: attributes

extension AttributeScopes.FoundationAttributes {
    @frozen public enum PresentationIntentAttribute: CodableAttributedStringKey {
        public typealias Value = PresentationIntent
        public static let name = "NSPresentationIntent"
    }

    @frozen public enum MarkdownSourcePositionAttribute: CodableAttributedStringKey {
        public typealias Value = AttributedString.MarkdownSourcePosition
        public static let name = "NSMarkdownSourcePosition"
    }

    @frozen public enum InflectionAlternativeAttribute: CodableAttributedStringKey, MarkdownDecodableAttributedStringKey, ObjectiveCConvertibleAttributedStringKey {
        public typealias Value = AttributedString
        public typealias ObjectiveCValue = NSObject
        public static let name = "NSInflectionAlternative"
        public static let markdownName = "inflectionAlternative"

        public static func decodeMarkdown(from decoder: any Decoder) throws -> AttributedString {
            try AttributedString(markdown: decoder.singleValueContainer().decode(String.self))
        }

        public static func objectiveCValue(for value: AttributedString) throws -> NSObject {
            NSAttributedString(value)
        }

        public static func value(for object: NSObject) throws -> AttributedString {
            guard let string = object as? NSAttributedString else { throw CocoaError(.coderInvalidValue) }
            return AttributedString(string)
        }
    }
}

// MARK: parsing

@objc private protocol PearMarkdownParser {
    @objc(parseData:syntax:failurePolicy:languageCode:allowsExtendedAttributes:appliesSourcePositionAttributes:baseURL:error:)
    func parse(_ data: Data, syntax: Int, failurePolicy: Int, languageCode: String?, allowsExtendedAttributes: Int,
               appliesSourcePositionAttributes: Int, baseURL: URL?, error: NSErrorPointer) -> NSAttributedString?
    @objc(intentWithKind:identity:value:languageHint:alignments:parent:)
    func intent(kind: Int, identity: Int, value: Int, languageHint: String?, alignments: [NSNumber]?,
                parent: __NSPresentationIntent?) -> __NSPresentationIntent
}

private func _markdownParser() -> PearMarkdownParser {
    unsafeBitCast(NSClassFromString("_DarlingFoundationMarkdownParser")! as AnyObject, to: PearMarkdownParser.self)
}

/// one value of an inline attribute, decoded as its key says
private struct MarkdownValue: Decodable {
    static let key = CodingUserInfoKey(rawValue: "pear.markdown.key")!
    var apply: (inout AttributedSubstring) -> Void

    init(from decoder: any Decoder) throws {
        func decode<K: MarkdownDecodableAttributedStringKey>(_: K.Type) throws -> (inout AttributedSubstring) -> Void {
            let value = try K.decodeMarkdown(from: decoder)
            return { $0[K.self] = value }
        }
        let type = decoder.userInfo[Self.key] as! any MarkdownDecodableAttributedStringKey.Type
        apply = try decode(type)
    }
}

extension AttributedString {
    private init(markdown data: Data, options: MarkdownParsingOptions, baseURL: URL?,
                 keys: [String: any MarkdownDecodableAttributedStringKey.Type],
                 convert: (NSAttributedString) throws -> AttributedString) throws {
        var failure: NSError?
        // 2: the extended attributes as written
        let string = _markdownParser().parse(
            data, syntax: options.interpretedSyntax.rawValue, failurePolicy: options.failurePolicy.rawValue,
            languageCode: options.languageCode, allowsExtendedAttributes: options.allowsExtendedAttributes ? 2 : 0,
            appliesSourcePositionAttributes: options.appliesSourcePositionAttributes ? 1 : 0, baseURL: baseURL, error: &failure)
        if failure != nil && string == nil {
            throw CocoaError(.coderReadCorrupt)
        }
        guard let string else {
            self.init()
            return
        }
        var result = try convert(string)
        if options.allowsExtendedAttributes {
            let all = NSRange(location: 0, length: string.length)
            string.enumerateAttribute(NSAttributedString.Key("PearRawMarkdownAttributes"), in: all, options: []) { value, range, _ in
                guard let raw = value as? [String: Any], let r = Range(range, in: result) else { return }
                for (name, value) in raw {
                    guard let key = keys[name],
                          let json = try? JSONSerialization.data(withJSONObject: [value]) else { continue }
                    let decoder = JSONDecoder()
                    decoder.userInfo[MarkdownValue.key] = key
                    if let decoded = try? decoder.decode([MarkdownValue].self, from: json) {
                        decoded.first?.apply(&result[r])
                    }
                }
            }
        }
        if options.appliesSourcePositionAttributes {
            let source = String(decoding: data, as: UTF8.self)
            for (position, range) in result.runs[\.markdownSourcePosition] {
                if let position {
                    result[range].markdownSourcePosition = position.locating(in: source)
                }
            }
        }
        self = result
    }

    public init(markdown: Data, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: markdown, options: options, baseURL: baseURL,
                      keys: AttributeScopes.FoundationAttributes.markdownKeyTypes()) { AttributedString($0) }
    }

    public init(markdown: String, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(markdown.utf8), options: options, baseURL: baseURL)
    }

    public init<S: AttributeScope>(markdown: Data, including scope: S.Type, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: markdown, options: options, baseURL: baseURL, keys: S.markdownKeyTypes()) {
            try AttributedString($0, including: S.self)
        }
    }

    public init<S: AttributeScope>(markdown: Data, including scope: KeyPath<AttributeScopes, S.Type>, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: markdown, including: S.self, options: options, baseURL: baseURL)
    }

    public init<S: AttributeScope>(markdown: String, including scope: S.Type, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(markdown.utf8), including: S.self, options: options, baseURL: baseURL)
    }

    public init<S: AttributeScope>(markdown: String, including scope: KeyPath<AttributeScopes, S.Type>, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(markdown.utf8), including: S.self, options: options, baseURL: baseURL)
    }

    public init(contentsOf url: URL, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(contentsOf: url), options: options, baseURL: baseURL)
    }

    public init<S: AttributeScope>(contentsOf url: URL, including scope: S.Type, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(contentsOf: url), including: S.self, options: options, baseURL: baseURL)
    }

    public init<S: AttributeScope>(contentsOf url: URL, including scope: KeyPath<AttributeScopes, S.Type>, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(contentsOf: url), including: S.self, options: options, baseURL: baseURL)
    }
}

extension NSAttributedString {
    public convenience init(markdown: Data, options: AttributedString.MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(__markdown: markdown, options: options._bridgeToObjectiveC(), baseURL: baseURL)
    }

    public convenience init(markdown: String, options: AttributedString.MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(markdown.utf8), options: options, baseURL: baseURL)
    }

    public convenience init(contentsOf url: URL, options: AttributedString.MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        try self.init(markdown: Data(contentsOf: url), options: options, baseURL: baseURL)
    }
}
