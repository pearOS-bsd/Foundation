// SPDX-License-Identifier: BSD-2-Clause
// Measurement.FormatStyle: ICU's number formatter with a unit and a usage, as macOS 26.7.2 words it (the usage
// names, the coded form and the results are observed there).  swift-foundation has only a stub of this style.

extension MeasurementFormatUnitUsage where UnitType == UnitTemperature {
    public static var weather: Self { Self("weather") }
    public static var person: Self { Self("person") }
}

extension MeasurementFormatUnitUsage where UnitType == UnitLength {
    public static var person: Self { Self("person") }
    public static var road: Self { Self("road") }
    public static var personHeight: Self { Self("person-height") }
    public static var visibility: Self { Self("visiblty") }
    public static var focalLength: Self { Self("focal-length") }
    public static var rainfall: Self { Self("rainfall") }
    public static var snowfall: Self { Self("snowfall") }
}

extension MeasurementFormatUnitUsage where UnitType == UnitEnergy {
    public static var food: Self { Self("food") }
    public static var workout: Self { Self("food") }
}

extension MeasurementFormatUnitUsage where UnitType == UnitMass {
    public static var personWeight: Self { Self("person") }
}

extension MeasurementFormatUnitUsage where UnitType == UnitSpeed {
    public static var wind: Self { Self("wind") }
}

extension MeasurementFormatUnitUsage where UnitType == UnitPressure {
    public static var barometric: Self { Self("baromtrc") }
}

extension MeasurementFormatUnitUsage where UnitType == UnitVolume {
    public static var liquid: Self { Self("fluid") }
}

// ICU's names for the units of NSUnit, by symbol
private let _icuUnits: [String: String] = [
    "Mm": "megameter", "km": "kilometer", "hm": "hectometer", "dam": "dekameter", "m": "meter", "dm": "decimeter",
    "cm": "centimeter", "mm": "millimeter", "µm": "micrometer", "nm": "nanometer", "pm": "picometer", "in": "inch",
    "ft": "foot", "yd": "yard", "mi": "mile", "smi": "mile-scandinavian", "ly": "light-year", "NM": "nautical-mile",
    "ftm": "fathom", "fur": "furlong", "ua": "astronomical-unit", "au": "astronomical-unit", "pc": "parsec",
    "K": "kelvin", "°C": "celsius", "°F": "fahrenheit",
    "kJ": "kilojoule", "J": "joule", "kCal": "kilocalorie", "cal": "calorie", "kWh": "kilowatt-hour",
    "kg": "kilogram", "g": "gram", "dg": "decigram", "cg": "centigram", "mg": "milligram", "µg": "microgram",
    "ng": "nanogram", "pg": "picogram", "oz": "ounce", "lb": "pound", "st": "stone", "t": "tonne", "ton": "ton",
    "ct": "carat", "oz t": "ounce-troy",
    "m/s": "meter-per-second", "km/h": "kilometer-per-hour", "mph": "mile-per-hour", "kn": "knot",
    "N/m²": "pascal", "GPa": "gigapascal", "MPa": "megapascal", "kPa": "kilopascal", "hPa": "hectopascal",
    "inHg": "inch-ofhg", "bar": "bar", "mbar": "millibar", "mmHg": "millimeter-ofhg", "psi": "pound-force-per-square-inch",
    "ML": "megaliter", "kL": "kiloliter", "L": "liter", "dL": "deciliter", "cL": "centiliter", "mL": "milliliter",
    "km³": "cubic-kilometer", "m³": "cubic-meter", "dm³": "cubic-decimeter", "cm³": "cubic-centimeter",
    "mm³": "cubic-millimeter", "in³": "cubic-inch", "ft³": "cubic-foot", "yd³": "cubic-yard", "mi³": "cubic-mile",
    "af": "acre-foot", "bsh": "bushel", "tsp": "teaspoon", "tbsp": "tablespoon", "fl oz": "fluid-ounce",
    "cup": "cup", "pt": "pint", "qt": "quart", "gal": "gallon",
    "hr": "hour", "min": "minute", "s": "second", "ms": "millisecond", "µs": "microsecond", "ns": "nanosecond",
    "Mm²": "square-megameter", "km²": "square-kilometer", "m²": "square-meter", "cm²": "square-centimeter",
    "mm²": "square-millimeter", "µm²": "square-micrometer", "nm²": "square-nanometer", "in²": "square-inch",
    "ft²": "square-foot", "yd²": "square-yard", "mi²": "square-mile", "ac": "acre", "a": "are", "ha": "hectare",
    "°": "degree", "ʹ": "arc-minute", "ʺ": "arc-second", "rad": "radian", "rev": "revolution",
    "B": "byte", "byte": "byte", "bit": "bit", "kB": "kilobyte", "MB": "megabyte", "GB": "gigabyte", "TB": "terabyte",
    "PB": "petabyte", "kbit": "kilobit", "Mbit": "megabit", "Gbit": "gigabit", "Tbit": "terabit",
    "W": "watt", "TW": "terawatt", "GW": "gigawatt", "MW": "megawatt", "kW": "kilowatt", "mW": "milliwatt",
    "hp": "horsepower",
    "THz": "terahertz", "GHz": "gigahertz", "MHz": "megahertz", "kHz": "kilohertz", "Hz": "hertz",
    "A": "ampere", "mA": "milliampere", "V": "volt", "Ω": "ohm",
    "L/100km": "liter-per-100-kilometer", "mpg": "mile-per-gallon",
    "m/s²": "meter-per-square-second",
]

extension Measurement where UnitType: Dimension {
    public struct FormatStyle: Foundation.FormatStyle, Sendable {
        public struct UnitWidth: Codable, Hashable, Sendable {
            internal enum Option: Int, Codable, Hashable {
                case wide
                case abbreviated
                case narrow
            }
            internal var option: Option

            public static var wide: UnitWidth { UnitWidth(option: .wide) }
            public static var abbreviated: UnitWidth { UnitWidth(option: .abbreviated) }
            public static var narrow: UnitWidth { UnitWidth(option: .narrow) }

            internal var skeleton: String {
                switch option {
                case .wide: return "unit-width-full-name"
                case .abbreviated: return "unit-width-short"
                case .narrow: return "unit-width-narrow"
                }
            }
        }

        public var width: UnitWidth
        public var locale: Locale
        public var numberFormatStyle: FloatingPointFormatStyle<Double>?
        public var usage: MeasurementFormatUnitUsage<UnitType>?
        internal var _hidesScaleName = false

        public init(width: UnitWidth, locale: Locale = .autoupdatingCurrent,
                    usage: MeasurementFormatUnitUsage<UnitType> = .general,
                    numberFormatStyle: FloatingPointFormatStyle<Double>? = nil) {
            self.width = width
            self.locale = locale
            self.usage = usage
            self.numberFormatStyle = numberFormatStyle
        }

        public func locale(_ locale: Locale) -> FormatStyle {
            var copy = self
            copy.locale = locale
            return copy
        }

        public func format(_ measurement: Measurement<UnitType>) -> String {
            var value = measurement.value
            let symbol = measurement.unit.symbol
            var name = _icuUnits[symbol]
            if measurement.unit is UnitAcceleration && symbol == "g" { name = "g-force" }
            var usage = self.usage?.usage ?? "default"
            let number = numberFormatStyle.map { " " + $0.collection.skeleton } ?? ""
            if let unit = measurement.unit as? UnitTemperature, _hidesScaleName || usage != "asProvided" {
                // a temperature goes to the locale's scale for the usage and keeps its digits
                var degrees = Measurement<UnitTemperature>(value: value, unit: unit)
                if usage != "asProvided" {
                    degrees = degrees.converted(to: UnitTemperature(forLocale: locale, usage: MeasurementFormatUnitUsage<UnitTemperature>(usage)))
                }
                value = degrees.value
                name = _hidesScaleName ? "generic-temperature" : _icuUnits[degrees.unit.symbol]
                usage = "asProvided"
            }
            guard let name else {
                // a unit ICU does not know (a program's own): the number and the unit's symbol
                return _pearNumber(number.trimmingCharacters(in: .whitespaces), locale, value) + " " + symbol
            }
            let unit = name == "generic-temperature" ? "measure-unit/temperature-generic" : "unit/" + name
            let plain = unit + " " + width.skeleton + number
            if usage != "asProvided", let text = _pearNumberIfAble(unit + " usage/" + usage + " " + width.skeleton + number, locale, value) {
                return text
            }
            return _pearNumber(plain, locale, value)
        }

        private enum CodingKeys: String, CodingKey {
            case _hidesScaleName, locale, numberFormatStyle, usage, width
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            width = try c.decode(UnitWidth.self, forKey: .width)
            locale = try c.decode(Locale.self, forKey: .locale)
            usage = try c.decodeIfPresent(MeasurementFormatUnitUsage<UnitType>.self, forKey: .usage)
            numberFormatStyle = try c.decodeIfPresent(FloatingPointFormatStyle<Double>.self, forKey: .numberFormatStyle)
            _hidesScaleName = try c.decodeIfPresent(Bool.self, forKey: ._hidesScaleName) ?? false
        }

        public func encode(to encoder: any Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(width, forKey: .width)
            try c.encode(locale, forKey: .locale)
            try c.encodeIfPresent(usage, forKey: .usage)
            try c.encodeIfPresent(numberFormatStyle, forKey: .numberFormatStyle)
            try c.encode(_hidesScaleName, forKey: ._hidesScaleName)
        }
    }

    public func formatted<S: Foundation.FormatStyle>(_ style: S) -> S.FormatOutput where S.FormatInput == Measurement<UnitType> {
        style.format(self)
    }

    public func formatted() -> String {
        FormatStyle(width: .abbreviated).format(self)
    }
}

extension Measurement.FormatStyle where UnitType == UnitTemperature {
    public var hidesScaleName: Bool {
        get { _hidesScaleName }
        set { _hidesScaleName = newValue }
    }

    public init(width: Measurement<UnitType>.FormatStyle.UnitWidth = .abbreviated, locale: Locale = .autoupdatingCurrent,
                usage: MeasurementFormatUnitUsage<UnitType> = .general, hidesScaleName: Bool = false,
                numberFormatStyle: FloatingPointFormatStyle<Double>? = nil) {
        self.width = width
        self.locale = locale
        self.usage = usage
        self.numberFormatStyle = numberFormatStyle
        self._hidesScaleName = hidesScaleName
    }
}

extension Foundation.FormatStyle {
    public static func measurement<UnitType: Dimension>(
        width: Measurement<UnitType>.FormatStyle.UnitWidth, usage: MeasurementFormatUnitUsage<UnitType> = .general,
        numberFormatStyle: FloatingPointFormatStyle<Double>? = nil
    ) -> Self where Self == Measurement<UnitType>.FormatStyle {
        Measurement<UnitType>.FormatStyle(width: width, usage: usage, numberFormatStyle: numberFormatStyle)
    }

    public static func measurement(
        width: Measurement<UnitTemperature>.FormatStyle.UnitWidth = .abbreviated,
        usage: MeasurementFormatUnitUsage<UnitTemperature> = .general, hidesScaleName: Bool = false,
        numberFormatStyle: FloatingPointFormatStyle<Double>? = nil
    ) -> Self where Self == Measurement<UnitTemperature>.FormatStyle {
        Measurement<UnitTemperature>.FormatStyle(width: width, usage: usage, hidesScaleName: hidesScaleName,
                                                 numberFormatStyle: numberFormatStyle)
    }
}

extension UnitTemperature {
    @_disfavoredOverload
    public convenience init(forLocale locale: Locale, usage: MeasurementFormatUnitUsage<UnitTemperature> = .general) {
        // ICU's preference for the usage, read from its result
        let asked = usage.usage == "asProvided" ? "default" : usage.usage
        let text = _pearNumberIfAble("unit/celsius usage/" + asked + " unit-width-short", locale, 0) ?? ""
        let unit: UnitTemperature = text.contains("F") ? .fahrenheit : text.contains("K") ? .kelvin : .celsius
        self.init(symbol: unit.symbol, converter: unit.converter)
    }
}
