// SPDX-License-Identifier: BSD-2-Clause
// What swift-foundation's format styles and Locale.Components ask of Locale; here Locale is the overlay's, over NSLocale.
internal import _FoundationICU

extension Locale {
    internal var identifierCapturingPreferences: String { identifier }

    // the preferences that override what the identifier says are NSLocale's: not read here
    internal var forceHourCycle: Locale.HourCycle? { nil }
    internal var forceMeasurementSystem: Locale.MeasurementSystem? { nil }
    internal func forceFirstWeekday(_ calendar: Calendar.Identifier) -> Locale.Weekday? { nil }
    internal var _calendarIdentifier: Calendar.Identifier { calendar.identifier }

    internal static func legacyKey(forKey key: String) -> ICULegacyKey? {
        guard let name = key.withCString({ uloc_toLegacyKey($0) }) else { return nil }
        return ICULegacyKey(String(cString: name))
    }

    internal static func keywordValue(identifier: String, key: ICULegacyKey) -> String? {
        var buffer = [CChar](repeating: 0, count: 200)
        var status = U_ZERO_ERROR
        let length = uloc_getKeywordValue(identifier, key.key, &buffer, 199, &status)
        return status.rawValue <= 0 && length > 0 ? String(cString: buffer) : nil
    }

    public var region: Locale.Region? {
        let named = Locale.Components(identifier: identifier)
        return named.region ?? named.languageComponents.region ?? regionCode.map { Locale.Region($0) }
    }

    public var hourCycle: Locale.HourCycle {
        if let named = Locale.Components(identifier: identifier).hourCycle { return named }
        var status = U_ZERO_ERROR
        let generator = udatpg_open(identifier, &status)
        defer { udatpg_close(generator) }
        switch udatpg_getDefaultHourCycle(generator, &status) {
        case UDAT_HOUR_CYCLE_11: return .zeroToEleven
        case UDAT_HOUR_CYCLE_12: return .oneToTwelve
        case UDAT_HOUR_CYCLE_24: return .oneToTwentyFour
        default: return .zeroToTwentyThree
        }
    }

    public var currency: Locale.Currency? {
        Locale.Components(identifier: identifier).currency ?? currencyCode.map { Locale.Currency($0) }
    }

    public var numberingSystem: Locale.NumberingSystem {
        Locale.NumberingSystem(localeIdentifier: identifier)
    }

    public var measurementSystem: Locale.MeasurementSystem {
        if let named = Locale.Components(identifier: identifier).measurementSystem { return named }
        var status = U_ZERO_ERROR
        switch ulocdata_getMeasurementSystem(identifier, &status) {
        case UMS_US: return .us
        case UMS_UK: return .uk
        default: return .metric
        }
    }
}

extension Locale {
    public var language: Locale.Language {
        Locale.Language(identifier: identifier)
    }
}

extension Locale {
    public init(languageComponents: Locale.Language.Components) {
        self.init(identifier: languageComponents.identifier)
    }

    public init(languageCode: Locale.LanguageCode? = nil, script: Locale.Script? = nil, languageRegion: Locale.Region? = nil) {
        self.init(languageComponents: Locale.Language.Components(languageCode: languageCode, script: script, region: languageRegion))
    }
}

extension Locale {
    public init(components: Locale.Components) {
        self.init(identifier: components.icuIdentifier)
    }
}
