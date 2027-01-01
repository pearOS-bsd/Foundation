// SPDX-License-Identifier: BSD-2-Clause
// What swift-foundation's format styles and recurrence rules ask of Calendar, TimeZone, Date and Locale.  Upstream has
// its own Calendar and Locale; here they are the overlay's, over NSCalendar and NSLocale.
internal import _FoundationICU

extension Calendar {
    /// The components as a set of bits (the numbers of swift-foundation's).
    internal struct ComponentSet: OptionSet, Sendable {
        internal let rawValue: UInt
        internal init(rawValue: UInt) { self.rawValue = rawValue }
        internal init(_ components: Set<Component>) {
            self.init(rawValue: components.reduce(0) { $0 | 1 << ComponentSet.bit($1) })
        }
        internal init(_ components: Component...) { self.init(Set(components)) }
        internal init(single component: Component) { self.init(rawValue: 1 << ComponentSet.bit(component)) }

        private static let order: [(Component, Int)] = [
            (.era, 0), (.year, 1), (.month, 2), (.day, 3), (.hour, 4), (.minute, 5), (.second, 6), (.weekday, 7),
            (.weekdayOrdinal, 8), (.quarter, 9), (.weekOfMonth, 10), (.weekOfYear, 11), (.yearForWeekOfYear, 12),
            (.nanosecond, 13), (.calendar, 14), (.timeZone, 15), (.isLeapMonth, 16), (.dayOfYear, 18), (.isRepeatedDay, 19)]
        private static func bit(_ component: Component) -> Int { order.first { $0.0 == component }!.1 }

        internal var set: Set<Component> { Set(Self.order.filter { rawValue & 1 << $0.1 != 0 }.map { $0.0 }) }
        internal var count: Int { rawValue.nonzeroBitCount }

        internal var highestSetUnit: Component? {
            let order: [Component] = [.era, .year, .dayOfYear, .quarter, .month, .day, .hour, .minute, .second, .weekday,
                                      .weekdayOrdinal, .weekOfMonth, .weekOfYear, .yearForWeekOfYear, .nanosecond,
                                      .isLeapMonth, .isRepeatedDay]
            let present = set
            return order.first { present.contains($0) }
        }

        internal static let era = ComponentSet(rawValue: 1 << 0)
        internal static let year = ComponentSet(rawValue: 1 << 1)
        internal static let month = ComponentSet(rawValue: 1 << 2)
        internal static let day = ComponentSet(rawValue: 1 << 3)
        internal static let hour = ComponentSet(rawValue: 1 << 4)
        internal static let minute = ComponentSet(rawValue: 1 << 5)
        internal static let second = ComponentSet(rawValue: 1 << 6)
        internal static let weekday = ComponentSet(rawValue: 1 << 7)
        internal static let weekdayOrdinal = ComponentSet(rawValue: 1 << 8)
        internal static let quarter = ComponentSet(rawValue: 1 << 9)
        internal static let weekOfMonth = ComponentSet(rawValue: 1 << 10)
        internal static let weekOfYear = ComponentSet(rawValue: 1 << 11)
        internal static let yearForWeekOfYear = ComponentSet(rawValue: 1 << 12)
        internal static let nanosecond = ComponentSet(rawValue: 1 << 13)
        internal static let calendar = ComponentSet(rawValue: 1 << 14)
        internal static let timeZone = ComponentSet(rawValue: 1 << 15)
        internal static let isLeapMonth = ComponentSet(rawValue: 1 << 16)
        internal static let dayOfYear = ComponentSet(rawValue: 1 << 18)
        internal static let isRepeatedDay = ComponentSet(rawValue: 1 << 19)
    }

    private func _complete(_ result: inout DateComponents, _ components: ComponentSet, _ date: Date, _ calendar: Calendar) {
        if components.contains(.dayOfYear) {
            result.dayOfYear = calendar.ordinality(of: .day, in: .year, for: date)
        }
        if components.contains(.isRepeatedDay) {
            result.isRepeatedDay = false
        }
        if components.contains(.calendar) {
            result.calendar = self
        }
    }

    internal func _dateComponents(_ components: ComponentSet, from date: Date) -> DateComponents {
        var result = dateComponents(components.set, from: date.capped)
        _complete(&result, components, date.capped, self)
        return result
    }

    internal func _dateComponents(_ components: ComponentSet, from date: Date, in zone: TimeZone) -> DateComponents {
        var other = self
        other.timeZone = zone
        var result = other.dateComponents(components.set, from: date.capped)
        if components.contains(.timeZone) { result.timeZone = zone }
        other._complete(&result, components, date.capped, other)
        return result
    }

    internal var hasRepeatingMonths: Bool { identifier == .chinese }

    internal static func localeIdentifierWithCalendar(localeIdentifier: String, calendarIdentifier: Calendar.Identifier) -> String? {
        var parts = Locale.Components(identifier: localeIdentifier)
        parts.calendar = calendarIdentifier
        return parts.icuIdentifier
    }
}

extension Calendar.Identifier {
    internal static var legacyKeywordKey: ICULegacyKey { ICULegacyKey("calendar") }

    internal var cldrIdentifier: String {
        switch self {
        case .gregorian: return "gregorian"
        case .buddhist: return "buddhist"
        case .chinese: return "chinese"
        case .coptic: return "coptic"
        case .ethiopicAmeteMihret: return "ethiopic"
        case .ethiopicAmeteAlem: return "ethioaa"
        case .hebrew: return "hebrew"
        case .iso8601: return "iso8601"
        case .indian: return "indian"
        case .islamic: return "islamic"
        case .islamicCivil: return "islamic-civil"
        case .japanese: return "japanese"
        case .persian: return "persian"
        case .republicOfChina: return "roc"
        case .islamicTabular: return "islamic-tbla"
        case .islamicUmmAlQura: return "islamic-umalqura"
        @unknown default: return "gregorian"
        }
    }
}

extension TimeZone {
    internal static var legacyKeywordKey: ICULegacyKey { ICULegacyKey("timezone") }
    public static var gmt: TimeZone { TimeZone(secondsFromGMT: 0)! }

    /// The offset of a zone that is nothing but an offset.
    internal var fixedOffsetFromGMT: Int? {
        identifier == "GMT" || identifier.hasPrefix("GMT+") || identifier.hasPrefix("GMT-") ? secondsFromGMT() : nil
    }
}

extension DateComponents {
    internal func scaled(by value: Int) -> DateComponents {
        var result = self
        if let x = era { result.era = x * value }
        if let x = year { result.year = x * value }
        if let x = month { result.month = x * value }
        if let x = day { result.day = x * value }
        if let x = dayOfYear { result.dayOfYear = x * value }
        if let x = hour { result.hour = x * value }
        if let x = minute { result.minute = x * value }
        if let x = second { result.second = x * value }
        if let x = nanosecond { result.nanosecond = x * value }
        if let x = quarter { result.quarter = x * value }
        if let x = weekOfMonth { result.weekOfMonth = x * value }
        if let x = weekOfYear { result.weekOfYear = x * value }
        if let x = yearForWeekOfYear { result.yearForWeekOfYear = x * value }
        return result
    }
}

extension Date {
    internal static var validCalendarRange: ClosedRange<Date> {
        Date(timeIntervalSinceReferenceDate: -211845067200.0)...Date(timeIntervalSinceReferenceDate: 15927175497600.0)
    }
    internal var capped: Date { max(min(self, Date.validCalendarRange.upperBound), Date.validCalendarRange.lowerBound) }
    internal var isValidForEnumeration: Bool { Date.validCalendarRange.contains(self) }
}

extension Calendar.Identifier {
    internal init?(identifierString id: String) {
        let all: [Calendar.Identifier] = [.gregorian, .buddhist, .chinese, .coptic, .ethiopicAmeteMihret, .ethiopicAmeteAlem,
                                          .hebrew, .iso8601, .indian, .islamic, .islamicCivil, .japanese, .persian,
                                          .republicOfChina, .islamicTabular, .islamicUmmAlQura]
        let names = ["ethiopic-amete-alem": "ethioaa"]
        guard let found = all.first(where: { $0.cldrIdentifier == names[id] ?? id }) else { return nil }
        self = found
    }
}

extension Calendar.Component {
    internal var icuFieldCode: UCalendarDateFields? {
        switch self {
        case .era: return UCAL_ERA
        case .year: return UCAL_YEAR
        case .month: return UCAL_MONTH
        case .day: return UCAL_DAY_OF_MONTH
        case .hour: return UCAL_HOUR_OF_DAY
        case .minute: return UCAL_MINUTE
        case .second: return UCAL_SECOND
        case .weekday: return UCAL_DAY_OF_WEEK
        case .weekdayOrdinal: return UCAL_DAY_OF_WEEK_IN_MONTH
        case .quarter: return UCalendarDateFields(rawValue: 4444)
        case .weekOfMonth: return UCAL_WEEK_OF_MONTH
        case .weekOfYear: return UCAL_WEEK_OF_YEAR
        case .yearForWeekOfYear: return UCAL_YEAR_WOY
        case .isLeapMonth: return UCAL_IS_LEAP_MONTH
        case .dayOfYear: return UCAL_DAY_OF_YEAR
        default: return nil
        }
    }

    internal init?(_ icuFieldCode: UCalendarDateFields) {
        switch icuFieldCode {
        case UCAL_ERA: self = .era
        case UCAL_YEAR, UCAL_EXTENDED_YEAR: self = .year
        case UCAL_MONTH: self = .month
        case UCAL_WEEK_OF_YEAR: self = .weekOfYear
        case UCAL_WEEK_OF_MONTH: self = .weekOfMonth
        case UCAL_DATE, UCAL_DAY_OF_MONTH: self = .day
        case UCAL_DAY_OF_YEAR: self = .dayOfYear
        case UCAL_DAY_OF_WEEK: self = .weekday
        case UCAL_DAY_OF_WEEK_IN_MONTH: self = .weekdayOrdinal
        case UCAL_HOUR, UCAL_HOUR_OF_DAY: self = .hour
        case UCAL_MINUTE: self = .minute
        case UCAL_SECOND: self = .second
        case UCAL_ZONE_OFFSET: self = .timeZone
        case UCAL_YEAR_WOY: self = .yearForWeekOfYear
        case UCAL_IS_LEAP_MONTH: self = .isLeapMonth
        default: return nil
        }
    }
}

extension ComparisonResult {
    internal init<T: Comparable>(_ a: T, _ b: T) {
        self = a < b ? .orderedAscending : (a > b ? .orderedDescending : .orderedSame)
    }
}

extension Double {
    internal func rounded(increment: Double, rule: FloatingPointRoundingRule = .toNearestOrEven) -> Double {
        (self / increment).rounded(rule) * increment
    }
}

extension StringProtocol {
    internal func _trimmingWhitespace() -> String {
        String(unicodeScalars.drop(while: { $0.properties.isWhitespace }).reversed()
            .drop(while: { $0.properties.isWhitespace }).reversed().map(Character.init))
    }
}

extension TimeInterval {
    internal init(_ duration: Duration) {
        self = Double(duration.components.seconds) + 1e-18 * Double(duration.components.attoseconds)
    }
}
