// pearOS: Morphology and InflectionRule, how a word agrees grammatically (not in the published swift-foundation).
// Declarations as in macOS's swiftinterface; values and the coded form observed on macOS (tests/parity).

public struct Morphology: Hashable, Codable, Sendable {
    public enum GrammaticalGender: Int, Hashable, Sendable, CaseIterable { case feminine = 1, masculine, neuter }
    public enum PartOfSpeech: Int, Hashable, Sendable, CaseIterable {
        case determiner = 1, pronoun, letter, adverb, particle, adjective, adposition, verb, noun, conjunction, numeral,
             interjection, preposition, abbreviation
    }
    public enum GrammaticalNumber: Int, Hashable, Sendable, CaseIterable {
        case singular = 1, zero, plural, pluralTwo, pluralFew, pluralMany
    }
    public enum GrammaticalCase: Int, Hashable, Sendable, CaseIterable {
        case nominative = 1, accusative, dative, genitive, prepositional, ablative, adessive, allative, elative, illative,
             essive, inessive, locative, translative
    }
    public enum GrammaticalPerson: Int, Hashable, Sendable, CaseIterable { case first = 1, second, third }
    public enum PronounType: Int, Hashable, Sendable, CaseIterable { case personal = 1, reflexive, possessive }
    public enum Determination: Int, Hashable, Sendable, CaseIterable { case independent = 1, dependent }
    public enum Definiteness: Int, Hashable, Sendable, CaseIterable { case indefinite = 1, definite }

    public var grammaticalGender: GrammaticalGender?
    public var partOfSpeech: PartOfSpeech?
    public var number: GrammaticalNumber?
    public var grammaticalCase: GrammaticalCase?
    public var grammaticalPerson: GrammaticalPerson?
    public var pronounType: PronounType?
    public var determination: Determination?
    public var definiteness: Definiteness?

    public init() {}

    public var isUnspecified: Bool { self == Morphology() }

    // the coded form names the values; the plural numbers go by their CLDR categories
    private enum CodingKeys: String, CodingKey {
        case grammaticalGender, partOfSpeech, number, grammaticalCase, grammaticalPerson, pronounType, determination,
             definiteness
    }

    private static let numberNames: [GrammaticalNumber: String] = [
        .singular: "one", .zero: "zero", .plural: "other", .pluralTwo: "two", .pluralFew: "few", .pluralMany: "many"]

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(grammaticalGender.map { "\($0)" }, forKey: .grammaticalGender)
        try c.encodeIfPresent(partOfSpeech.map { "\($0)" }, forKey: .partOfSpeech)
        try c.encodeIfPresent(number.flatMap { Self.numberNames[$0] }, forKey: .number)
        try c.encodeIfPresent(grammaticalCase.map { "\($0)" }, forKey: .grammaticalCase)
        try c.encodeIfPresent(grammaticalPerson.map { "\($0)" }, forKey: .grammaticalPerson)
        try c.encodeIfPresent(pronounType.map { "\($0)" }, forKey: .pronounType)
        try c.encodeIfPresent(determination.map { "\($0)" }, forKey: .determination)
        try c.encodeIfPresent(definiteness.map { "\($0)" }, forKey: .definiteness)
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func named<T: CaseIterable>(_ key: CodingKeys, _ type: T.Type) throws -> T? {
            guard let name = try c.decodeIfPresent(String.self, forKey: key) else { return nil }
            return T.allCases.first { "\($0)" == name }
        }
        grammaticalGender = try named(.grammaticalGender, GrammaticalGender.self)
        partOfSpeech = try named(.partOfSpeech, PartOfSpeech.self)
        if let name = try c.decodeIfPresent(String.self, forKey: .number) {
            number = Self.numberNames.first { $0.value == name }?.key
        }
        grammaticalCase = try named(.grammaticalCase, GrammaticalCase.self)
        grammaticalPerson = try named(.grammaticalPerson, GrammaticalPerson.self)
        pronounType = try named(.pronounType, PronounType.self)
        determination = try named(.determination, Determination.self)
        definiteness = try named(.definiteness, Definiteness.self)
    }
}

public enum InflectionRule: Hashable, Codable, Sendable {
    case automatic
    case explicit(Morphology)

    public init(morphology: Morphology) {
        self = .explicit(morphology)
    }

    // automatic is coded as true, an explicit rule as its morphology
    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if (try? c.decode(Bool.self)) != nil {
            self = .automatic
        } else {
            self = .explicit(try c.decode(Morphology.self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .automatic: try c.encode(true)
        case .explicit(let morphology): try c.encode(morphology)
        }
    }
}
