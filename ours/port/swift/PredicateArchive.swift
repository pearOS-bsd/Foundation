// SPDX-License-Identifier: BSD-2-Clause
// The allow list that archived predicates are decoded with. swift-foundation's implementation needs Apple's private
// ReflectionInternal, so decoding an archived predicate fails with a DecodingError.

public struct PredicateCodableConfiguration: Sendable {
    internal var allowed: [String: ObjectIdentifier] = [:]

    public init() {}

    public static var standardConfiguration: PredicateCodableConfiguration { PredicateCodableConfiguration() }

    public mutating func allowType(_ type: Any.Type, identifier: String? = nil) {
        allowed[identifier ?? _typeName(type, qualified: true)] = ObjectIdentifier(type)
    }
}

extension Predicate: DecodableWithConfiguration {
    public init(from decoder: Decoder, configuration: PredicateCodableConfiguration) throws {
        throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: decoder.codingPath,
                                                                debugDescription: "Archived predicates cannot be decoded."))
    }
}
