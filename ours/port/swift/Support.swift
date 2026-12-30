// pearOS: the few internal helpers of swift-foundation that the files copied into upstream/swift-foundation use,
// written over what this module already has.

package enum EmptyCodingKeys: CodingKey { }
package enum DefaultAssociatedValueCodingKeys1: String, CodingKey { case _0 }
package enum DefaultAssociatedValueCodingKeys2: String, CodingKey { case _0, _1 }

extension UInt8 {
    static var carriageReturn: UInt8 { 0x0D }
    static var newline: UInt8 { 0x0A }
}

extension Substring {
    /// swift-foundation searches natively; here the NSString search of the overlay does it
    func _range(of other: Substring, options: String.CompareOptions) throws -> Range<Index>? {
        range(of: other, options: options)
    }
}

/// an NS_OPTIONS type of the Clang module; Foundation makes it a value an attribute can hold
extension InlinePresentationIntent: Hashable, Codable, @unchecked Sendable {
    public init(from decoder: Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(UInt.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(rawValue)
    }
}
