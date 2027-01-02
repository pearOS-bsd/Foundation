// SPDX-License-Identifier: BSD-2-Clause
// The Swift half of Foundation: run with Apple's and again with ours (tests/parity/run.py), the lines are compared.
import Foundation

func S(_ k: String, _ v: Any?) { print("\(k): \(v.map { "\($0)".replacingOccurrences(of: "\n", with: "\\n") } ?? "nil")") }

struct Item: Codable, Equatable { var name: String; var count: Int; var when: Date; var tags: [String]; var url: URL? }

func strings() {
    let s = "Hello, Wörld /tmp/a.b.txt"
    S("strings.bridge", (s as NSString).length)
    S("strings.back", NSString(string: "abc") as String)
    S("strings.upper", s.uppercased())
    S("strings.capitalized", s.capitalized)
    S("strings.components", s.components(separatedBy: " ").joined(separator: "|"))
    S("strings.trim", "  pad \n".trimmingCharacters(in: .whitespacesAndNewlines))
    S("strings.replace", s.replacingOccurrences(of: "l", with: "L"))
    S("strings.range", s.range(of: "Wör").map { s.distance(from: s.startIndex, to: $0.lowerBound) })
    S("strings.format", String(format: "%d-%.2f-%@", 4, 2.5, "x" as NSString))
    S("strings.lastPath", (s as NSString).lastPathComponent)
    S("strings.localized", NSLocalizedString("missing.key", comment: ""))
    S("strings.utf8", s.data(using: .utf8)?.count)
    S("strings.fromData", String(data: Data([104, 105]), encoding: .utf8))
    S("strings.compare", "a10".localizedStandardCompare("a9") == .orderedDescending)
    S("strings.contains", s.localizedCaseInsensitiveContains("WÖRLD"))
}

func bridging() {
    let a: NSArray = [1, 2, 3] as NSArray
    S("bridging.array", a.count)
    S("bridging.arrayBack", (a as? [Int])?.reduce(0, +))
    let d = ["a": 1, "b": 2] as NSDictionary
    S("bridging.dictionary", d["b"])
    S("bridging.dictionaryBack", (d as? [String: Int])?.keys.sorted())
    let set = Set([1, 2]) as NSSet
    S("bridging.set", set.contains(2))
    let n = 42 as NSNumber
    S("bridging.number", n.intValue + (n as! Int))
    S("bridging.bool", NSNumber(value: true) as? Bool)
    let e = NSError(domain: "d", code: 7, userInfo: [NSLocalizedDescriptionKey: "boom"]) as Error
    S("bridging.error", e.localizedDescription)
    S("bridging.errorCode", (e as NSError).code)
    let value = NSValue(range: NSRange(location: 1, length: 2))
    S("bridging.range", Range(value.rangeValue))
}

func values() {
    let url = URL(fileURLWithPath: "/usr/local/lib/x.tar.gz")
    S("values.urlPath", url.path)
    S("values.urlLast", url.lastPathComponent)
    S("values.urlExt", url.pathExtension)
    S("values.urlParent", url.deletingLastPathComponent().path)
    S("values.urlAppend", URL(fileURLWithPath: "/a").appendingPathComponent("b").appendingPathExtension("c").path)
    S("values.urlString", URL(string: "https://example.com/p?q=1")?.host)
    var data = Data([1, 2, 3])
    data.append(contentsOf: [4, 5])
    S("values.data", data.map { String($0) }.joined(separator: ","))
    S("values.dataBase64", data.base64EncodedString())
    S("values.dataSlice", data[1..<3].count)
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    S("values.date", date)
    S("values.dateAdd", date.addingTimeInterval(60).timeIntervalSince(date))
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    let c = cal.dateComponents([.year, .month, .day, .hour], from: date)
    S("values.components", "\(c.year!)-\(c.month!)-\(c.day!) \(c.hour!)")
    S("values.uuid", UUID(uuidString: "e621e1f8-c36c-495a-93fc-0c247a3e6e5f")?.uuidString)
    var indexes = IndexSet([1, 2, 3, 7])
    indexes.remove(2)
    S("values.indexSet", indexes.map { String($0) }.joined(separator: ","))
    S("values.indexPath", IndexPath(indexes: [1, 2, 3]).count)
    var comps = URLComponents(string: "http://h/x")!
    comps.queryItems = [URLQueryItem(name: "a", value: "b c")]
    S("values.query", comps.string)
    S("values.characterSet", CharacterSet.decimalDigits.contains("7"))
    S("values.decimal", Decimal(string: "0.1")! + Decimal(string: "0.2")!)
    S("values.locale", Locale(identifier: "ro_RO").decimalSeparator)
}

func coding() {
    let item = Item(name: "n", count: 3, when: Date(timeIntervalSinceReferenceDate: 10), tags: ["a", "b"],
                    url: URL(string: "http://x/y"))
    let j = JSONEncoder()
    j.outputFormatting = .sortedKeys
    let json = try! j.encode(item)
    S("coding.json", String(data: json, encoding: .utf8))
    S("coding.jsonBack", try! JSONDecoder().decode(Item.self, from: json) == item)
    let p = PropertyListEncoder()
    p.outputFormat = .xml
    let plist = try! p.encode(item)
    S("coding.plistBack", try! PropertyListDecoder().decode(Item.self, from: plist) == item)
    S("coding.plistLength", plist.count)
    do { _ = try JSONDecoder().decode(Item.self, from: Data("{}".utf8)) } catch { S("coding.error", error.localizedDescription) }
}

func system() {
    let path = NSTemporaryDirectory() + "pear-fnd-swift-\(ProcessInfo.processInfo.processIdentifier)"
    let fm = FileManager.default
    try? fm.createDirectory(atPath: path, withIntermediateDirectories: true)
    let file = URL(fileURLWithPath: path).appendingPathComponent("f")
    try! Data("content".utf8).write(to: file, options: .atomic)
    S("system.read", String(data: try! Data(contentsOf: file), encoding: .utf8))
    S("system.list", try! fm.contentsOfDirectory(atPath: path))
    S("system.size", (try! fm.attributesOfItem(atPath: file.path))[.size] as? Int)
    try? fm.removeItem(atPath: path)
    S("system.gone", !fm.fileExists(atPath: path))
    var seen = 0
    let name = Notification.Name("pear.swift")
    let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
        seen += note.userInfo?["v"] as? Int ?? 0
    }
    NotificationCenter.default.post(name: name, object: nil, userInfo: ["v": 5])
    NotificationCenter.default.removeObserver(token)
    S("system.notification", seen)
    var fired = false
    let timer = Timer.scheduledTimer(withTimeInterval: 0.01, repeats: false) { _ in fired = true }
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
    S("system.timer", fired && !timer.isValid)
    let q = OperationQueue()
    var sum = 0
    let lock = NSLock()
    for i in 1...10 { q.addOperation { lock.lock(); sum += i; lock.unlock() } }
    q.waitUntilAllOperationsAreFinished()
    S("system.queue", sum)
    UserDefaults.standard.set("v", forKey: "pearSwiftKey")
    S("system.defaults", UserDefaults.standard.string(forKey: "pearSwiftKey"))
    UserDefaults.standard.removeObject(forKey: "pearSwiftKey")
}

// API newer than the 5.3 overlay (ours/port/swift, upstream/swift-foundation)
func modern() {
    let date = Date(timeIntervalSince1970: 1_700_000_000.9996)
    S("modern.iso", date.ISO8601Format())
    S("modern.isoStyle", date.formatted(Date.ISO8601FormatStyle(dateSeparator: .omitted, dateTimeSeparator: .space,
        timeSeparator: .omitted, timeZoneSeparator: .colon, includingFractionalSeconds: true,
        timeZone: TimeZone(secondsFromGMT: -12600)!)))
    S("modern.now", abs(Date.now.timeIntervalSinceNow) < 5)
    let dir = URL(filePath: "/tmp/a b/", directoryHint: .inferFromPath)
    S("modern.url", dir.absoluteString)
    S("modern.urlFile", URL(filePath: "/tmp/x", directoryHint: .notDirectory).absoluteString)
    S("modern.urlFound", URL(filePath: "/tmp", directoryHint: .checkFileSystem).absoluteString)
    S("modern.path", dir.path(percentEncoded: false))
    S("modern.pathEncoded", dir.path())
    S("modern.stringData", "héllo".data(using: .utf8)?.count)
    let code: Locale.LanguageCode = "EN"
    S("modern.code", "\(code.identifier) \(code == Locale.LanguageCode("en")) \(Locale.LanguageCode.unidentified.identifier)")
    S("modern.codeJSON", String(data: try! JSONEncoder().encode([code]), encoding: .utf8))
    let chinese = Locale.Language(identifier: "zh-TW")
    S("modern.language", "\(chinese.languageCode?.identifier ?? "-") \(chinese.script?.identifier ?? "-") \(chinese.region?.identifier ?? "-")")
    let romanian = Locale.Language(identifier: "ro")
    S("modern.likely", "\(romanian.script?.identifier ?? "-") \(romanian.region?.identifier ?? "-")")
    S("modern.equivalent", chinese.isEquivalent(to: Locale.Language(identifier: "zh-Hant-TW")))
    S("modern.maximal", Locale.Language(identifier: "ro").maximalIdentifier)
    S("modern.localeLanguage", Locale(identifier: "ro_RO").language.languageCode?.identifier)
    S("modern.localeMade", Locale(languageCode: "pt", languageRegion: "BR").identifier)
    let name = "x", count = 3
    S("modern.localized", String(localized: "Item \(name) 100% of \(count)"))
    S("modern.localizedPlain", String(localized: "50% done"))
}

func runs(_ s: AttributedString) -> String {
    s.runs.map { run in
        var parts = [String(s[run.range].characters)]
        if let link = run.link { parts.append("link=\(link)") }
        if let language = run.languageIdentifier { parts.append("lang=\(language)") }
        if let intent = run.inlinePresentationIntent { parts.append("intent=\(intent.rawValue)") }
        return parts.joined(separator: " ")
    }.joined(separator: " | ")
}

func attributed() {
    var s = AttributedString("Hello, wörld 👋 again")
    S("as.count", "\(s.characters.count) \(s.unicodeScalars.count)")
    let hello = s.range(of: "Hello")!
    s[hello].link = URL(string: "https://pearos.xyz")
    s[hello].inlinePresentationIntent = .stronglyEmphasized
    s[s.range(of: "wörld")!].languageIdentifier = "de"
    S("as.runs", runs(s))
    s.append(AttributedString("!"))
    s.insert(AttributedString(">> "), at: s.startIndex)
    S("as.edited", runs(s))
    s.removeSubrange(s.range(of: ">> ")!)
    S("as.sub", runs(AttributedString(s[s.range(of: "lo, wö")!])))
    S("as.byLink", s.runs[\.link].map { "\($0.0?.host() ?? "-"):\(String(s[$0.1].characters))" }.joined(separator: " | "))
    var container = AttributeContainer()
    container.languageIdentifier = "ro"
    s.mergeAttributes(container, mergePolicy: .keepCurrent)
    S("as.merged", runs(s))
    let ns = NSAttributedString(s)
    var names: [String] = []
    ns.enumerateAttributes(in: NSRange(location: 0, length: ns.length)) { attributes, range, _ in
        names.append("\(range.location),\(range.length):\(attributes.keys.map { $0.rawValue }.sorted().joined(separator: "+"))")
    }
    S("as.toNS", names.joined(separator: " "))
    let back = AttributedString(ns)
    S("as.fromNS", runs(back))
    S("as.equal", back == s)
    let json = try! JSONEncoder().encode(s)
    let decoded = try! JSONDecoder().decode(AttributedString.self, from: json)
    S("as.coded", runs(decoded))
    S("as.scope", AttributeScopes.FoundationAttributes.LinkAttribute.name)
    var m = Morphology()
    m.number = .pluralFew
    m.grammaticalGender = .neuter
    let coder = JSONEncoder()
    coder.outputFormatting = .sortedKeys
    S("as.morphology", String(data: try! coder.encode([m, Morphology()]), encoding: .utf8))
    S("as.morphologyBack", try! JSONDecoder().decode(Morphology.self, from: coder.encode(m)) == m)
    S("as.inflection", String(data: try! coder.encode([InflectionRule.automatic, .explicit(m)]), encoding: .utf8))
}

func resources() {
    let name = "x"
    let r = LocalizedStringResource("Open \(name)", table: "T", locale: Locale(identifier: "en_US"))
    S("res.key", "\(r.key) \(r.table ?? "-")")
    S("res.string", String(localized: r))
    S("res.literal", String(localized: "Plain" as LocalizedStringResource))
    if #available(macOS 26, *) { S("res.locales", Locale.preferredLocales.map { $0.identifier }.joined(separator: " ")) }
}

// what Preview and Finder are built against: two predicate expressions, a codable ComparisonResult and the
// asynchronous sequence of notifications
func applications() {
    if #available(macOS 14, *) {
        let insensitive = Predicate<String> {
            PredicateExpressions.build_Equal(
                lhs: PredicateExpressions.build_caseInsensitiveCompare(PredicateExpressions.build_Arg($0), PredicateExpressions.build_Arg("ABC")),
                rhs: PredicateExpressions.build_Arg(ComparisonResult.orderedSame))
        }
        let contains = Predicate<String> {
            PredicateExpressions.build_localizedStandardContains(PredicateExpressions.build_Arg($0), PredicateExpressions.build_Arg("WORLD"))
        }
        S("apps.caseInsensitive", "\((try? insensitive.evaluate("abc")) ?? false) \((try? insensitive.evaluate("abd")) ?? true)")
        S("apps.standardContains", "\((try? contains.evaluate("Hello, W\u{f6}rld")) ?? false) \((try? contains.evaluate("Hello")) ?? true)")
    }
    let data = try! JSONEncoder().encode([ComparisonResult.orderedAscending, .orderedSame, .orderedDescending])
    S("apps.comparison", String(data: data, encoding: .utf8))
    S("apps.comparisonBack", try! JSONDecoder().decode([ComparisonResult].self, from: data).map { $0.rawValue })
    let center = NotificationCenter()
    let name = Notification.Name("PearSequence")
    let sequence = center.notifications(named: name)
    center.post(name: name, object: "before-iterator")
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        var iterator = sequence.makeAsyncIterator()
        center.post(name: name, object: "first")
        center.post(name: name, object: "second")
        for _ in 0..<2 { S("apps.notification", (await iterator.next())?.object) }
        done.signal()
    }
    S("apps.sequence", done.wait(timeout: .now() + 5) == .success)
}

// what the frameworks Finder loads import
func finder() {
    let en = Locale(identifier: "en_US")
    let de = Locale(identifier: "de_DE")
    let base = URL(fileURLWithPath: "/tmp/pear", isDirectory: true)
    for (key, part) in [("plain", "a"), ("slash", "a/"), ("deep", "a/b c"), ("empty", ""), ("lead", "/x")] {
        S("finder.url.path.\(key)", base.appending(path: part).absoluteString)
        S("finder.url.component.\(key)", base.appending(component: part).absoluteString)
    }
    S("finder.url.isDir", base.appending(path: "d", directoryHint: .isDirectory).absoluteString)
    S("finder.url.check", URL(fileURLWithPath: "/usr").appending(path: "lib", directoryHint: .checkFileSystem).absoluteString)
    let web = URL(string: "https://example.com/p?a=1")!
    S("finder.url.query", web.appending(queryItems: [URLQueryItem(name: "b c", value: "&d"), URLQueryItem(name: "e", value: nil)]).absoluteString)
    S("finder.url.webPath", web.appending(path: "z y").absoluteString)
    S("finder.url.temporary", URL.temporaryDirectory.path == URL(fileURLWithPath: NSTemporaryDirectory()).path)
    S("finder.url.caches", URL.cachesDirectory.path.hasSuffix("/Library/Caches"))
    let low = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    let high = UUID(uuidString: "01000000-0000-0000-0000-000000000000")!
    S("finder.uuid", [low < high, high < low, low < low])
    let counts: [Int64] = [0, 1, 512, 999, 1000, 1024, 15_000, 999_499, 999_500, 1_234_567, 1_000_000_000, 5_368_709_120, 1_500_000_000_000]
    for style in [ByteCountFormatStyle.Style.file, .memory] {
        for count in counts {
            S("finder.bytes.\(style).\(count)", ByteCountFormatStyle(style: style, locale: en).format(count))
        }
    }
    S("finder.bytes.de", ByteCountFormatStyle(style: .file, locale: de).format(1_234_567))
    S("finder.bytes.deZero", ByteCountFormatStyle(style: .file, locale: de).format(0))
    S("finder.bytes.noSpell", ByteCountFormatStyle(style: .file, spellsOutZero: false, locale: en).format(0))
    S("finder.bytes.actual", ByteCountFormatStyle(style: .file, includesActualByteCount: true, locale: en).format(1_234_567))
    S("finder.bytes.units", ByteCountFormatStyle(style: .file, allowedUnits: [.mb], locale: en).format(5_000))
    S("finder.bytes.generic", Int(2_000_000).formatted(ByteCountFormatStyle(style: .file, locale: en)))
    let start = Date(timeIntervalSince1970: 1_700_000_000)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    for (key, length) in [("s", 5.0), ("m", 125.0), ("h", 7384.0), ("exact", 3600.0), ("d", 200_000.0), ("zero", 0.0)] {
        let range = start..<start.addingTimeInterval(length)
        let style = Date.ComponentsFormatStyle(style: .condensedAbbreviated, locale: en, calendar: calendar, fields: [.hour, .minute, .second])
        S("finder.components.\(key)", style.format(range))
        S("finder.components.all.\(key)", Date.ComponentsFormatStyle(style: .condensedAbbreviated, locale: en, calendar: calendar, fields: nil).format(range))
        S("finder.components.de.\(key)", range.formatted(Date.ComponentsFormatStyle(style: .condensedAbbreviated, locale: de, calendar: calendar, fields: [.hour, .minute])))
    }
    for (key, style) in [("wide", Date.ComponentsFormatStyle.Style.wide), ("abbreviated", .abbreviated), ("narrow", .narrow), ("spellOut", .spellOut)] {
        S("finder.components.\(key)", Date.ComponentsFormatStyle(style: style, locale: en, calendar: calendar, fields: [.hour, .minute]).format(start..<start.addingTimeInterval(7384)))
    }
    struct Named: CodableWithConfiguration, Equatable {
        var name: String
        init(_ name: String) { self.name = name }
        init(from decoder: Decoder, configuration: String) throws {
            name = configuration + (try decoder.singleValueContainer().decode(String.self))
        }
        func encode(to encoder: Encoder, configuration: String) throws {
            var container = encoder.singleValueContainer()
            try container.encode(configuration + name)
        }
    }
    if #available(macOS 14, *) {
        let json = try! JSONEncoder().encode(Named("b"), configuration: "a")
        S("finder.json.encode", String(data: json, encoding: .utf8))
        S("finder.json.decode", try! JSONDecoder().decode(Named.self, from: json, configuration: "c").name)
    }
    let archiver = NSKeyedArchiver(requiringSecureCoding: true)
    archiver.encode([NSString("a"), NSString("b")] as NSArray, forKey: "array")
    archiver.encode(["k": NSNumber(value: 1)] as NSDictionary, forKey: "dictionary")
    archiver.finishEncoding()
    let unarchiver = try! NSKeyedUnarchiver(forReadingFrom: archiver.encodedData)
    S("finder.coder.array", unarchiver.decodeArrayOfObjects(ofClass: NSString.self, forKey: "array"))
    S("finder.coder.dictionary", unarchiver.decodeDictionary(withKeyClass: NSString.self, objectClass: NSNumber.self, forKey: "dictionary"))
    let path = NSTemporaryDirectory() + "parity.finder"
    FileManager.default.createFile(atPath: path, contents: nil)
    let writer = FileHandle(forWritingAtPath: path)!
    try! writer.write(contentsOf: Data([1, 2, 3, 4, 5]))
    try! writer.close()
    let reader = FileHandle(forReadingAtPath: path)!
    S("finder.file.read", try! reader.read(upToCount: 3)?.map { $0 })
    S("finder.file.rest", try! reader.read(upToCount: 10)?.map { $0 })
    S("finder.file.end", try! reader.read(upToCount: 10)?.map { $0 })
    try? FileManager.default.removeItem(atPath: path)
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        do {
            let (data, response) = try await URLSession.shared.data(for: URLRequest(url: URL(string: "data:text/plain,hello")!))
            S("finder.session", "\(String(decoding: data, as: UTF8.self)) \(response.mimeType ?? "")")
        } catch { S("finder.session", "error \((error as NSError).code)") }
        done.signal()
    }
    S("finder.session.done", done.wait(timeout: .now() + 10) == .success)
}

func formats() {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let later = date.addingTimeInterval(3 * 86400 + 5 * 3600 + 7 * 60 + 9)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Bucharest")!
    for id in ["en_US", "de_DE", "fr_FR", "ja_JP", "ro_RO", "en_GB"] {
        let locale = Locale(identifier: id)
        var style = Date.FormatStyle(date: .long, time: .standard, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        S("formats.\(id).date.long", date.formatted(style))
        style = Date.FormatStyle(date: .numeric, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        S("formats.\(id).date.numeric", date.formatted(style))
        style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        S("formats.\(id).date.abbreviated", date.formatted(style))
        S("formats.\(id).date.fields", date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .weekday(.wide).month(.wide).day(.twoDigits).year().hour().minute()))
        S("formats.\(id).date.symbols", date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .era().quarter().week().dayOfYear(.threeDigits).timeZone(.specificName(.long))))
        var interval = Date.IntervalFormatStyle(date: .abbreviated, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        S("formats.\(id).date.interval", (date..<later).formatted(interval))
        interval = Date.IntervalFormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month().day()
        S("formats.\(id).date.interval.days", (date..<later).formatted(interval))
        let relative = Date.RelativeFormatStyle(presentation: .named, unitsStyle: .wide, locale: locale, calendar: calendar)
        S("formats.\(id).date.relative", Date.now.addingTimeInterval(-86400 * 2.2).formatted(relative))
        S("formats.\(id).date.components", (date..<later).formatted(Date.ComponentsFormatStyle(style: .wide, locale: locale, calendar: calendar, fields: [.day, .hour])))
        S("formats.\(id).int", 1234567.formatted(IntegerFormatStyle<Int>(locale: locale)))
        S("formats.\(id).int.compact", 1234567.formatted(IntegerFormatStyle<Int>(locale: locale).notation(.compactName)))
        S("formats.\(id).int.currency", 1234.formatted(IntegerFormatStyle<Int>.Currency(code: "EUR", locale: locale)))
        S("formats.\(id).double", 1234.56789.formatted(FloatingPointFormatStyle<Double>(locale: locale).precision(.fractionLength(2))))
        S("formats.\(id).double.percent", 0.4567.formatted(FloatingPointFormatStyle<Double>.Percent(locale: locale)))
        S("formats.\(id).double.scientific", 123456.0.formatted(FloatingPointFormatStyle<Double>(locale: locale).notation(.scientific)))
        S("formats.\(id).decimal", Decimal(string: "9876543.21")!.formatted(Decimal.FormatStyle(locale: locale).grouping(.automatic).sign(strategy: .always())))
        S("formats.\(id).decimal.currency", Decimal(string: "-12.5")!.formatted(Decimal.FormatStyle.Currency(code: "USD", locale: locale).presentation(.fullName)))
        S("formats.\(id).list", ["a", "b", "c"].formatted(.list(type: .and).locale(locale)))
        S("formats.\(id).bytes", Int64(1_536_000).formatted(ByteCountFormatStyle(style: .file, locale: locale)))
        S("formats.\(id).duration.time", Duration.seconds(3725.5).formatted(Duration.TimeFormatStyle(pattern: .hourMinuteSecond, locale: locale)))
        S("formats.\(id).duration.units", Duration.seconds(93_725).formatted(Duration.UnitsFormatStyle(allowedUnits: [.days, .hours, .minutes], width: .wide).locale(locale)))
        S("formats.\(id).duration.narrow", Duration.seconds(65).formatted(Duration.UnitsFormatStyle(allowedUnits: [.minutes, .seconds], width: .narrow).locale(locale)))
        S("formats.\(id).iso8601", date.formatted(Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .colon)))
        S("formats.\(id).verbatim", date.formatted(Date.VerbatimFormatStyle(format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", locale: locale, timeZone: calendar.timeZone, calendar: calendar)))
        S("formats.\(id).locale.region", locale.region?.identifier)
        S("formats.\(id).locale.currency", locale.currency?.identifier)
        S("formats.\(id).locale.hourCycle", locale.hourCycle.rawValue)
        S("formats.\(id).locale.measurement", locale.measurementSystem.identifier)
        S("formats.\(id).locale.numbering", locale.numberingSystem.identifier)
        S("formats.\(id).locale.language", locale.language.languageCode?.identifier)
        S("formats.\(id).locale.script", locale.language.script?.identifier)
    }
    let components = Locale.Components(identifier: "fr_CA@calendar=buddhist;currency=CHF;hours=h23")
    S("formats.components.calendar", components.calendar.map { "\($0)" })
    S("formats.components.currency", components.currency?.identifier)
    S("formats.components.hourCycle", components.hourCycle?.rawValue)
    S("formats.components.locale", Locale(components: components).identifier)
    let english = Locale(identifier: "en_US")
    S("formats.parse.int", try? Int("1,234", format: IntegerFormatStyle<Int>(locale: english)))
    S("formats.parse.double", try? Double("12.5%", format: FloatingPointFormatStyle<Double>.Percent(locale: english)))
    S("formats.parse.decimal", try? Decimal("1,234.5", format: Decimal.FormatStyle(locale: english)))
    let strategy = Date.ParseStrategy(format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)", timeZone: calendar.timeZone)
    S("formats.parse.date", (try? Date("2024-03-05", strategy: strategy))?.timeIntervalSince1970)
    S("formats.parse.iso8601", (try? Date("2024-03-05T10:20:30Z", strategy: .iso8601))?.timeIntervalSince1970)
    S("formats.default.int", 42.formatted().count)
    S("formats.coding.date", (try? JSONDecoder().decode(Date.FormatStyle.self, from: JSONEncoder().encode(
        Date.FormatStyle(locale: english, calendar: calendar, timeZone: calendar.timeZone).year()))).map { date.formatted($0) })
    if #available(macOS 15, *) {
        let rule = Calendar.RecurrenceRule(calendar: calendar, frequency: .weekly, end: .afterOccurrences(4),
                                           weekdays: [.every(.monday), .every(.friday)])
        S("formats.recurrence.weekly", rule.recurrences(of: date).map { Int($0.timeIntervalSince1970) })
        let monthly = Calendar.RecurrenceRule(calendar: calendar, frequency: .monthly, end: .afterOccurrences(3), daysOfTheMonth: [-1])
        S("formats.recurrence.monthly", monthly.recurrences(of: date).map { Int($0.timeIntervalSince1970) })
    }
}

func asynchronous() {
    let path = NSTemporaryDirectory() + "parity.lines"
    FileManager.default.createFile(atPath: path, contents: Data("one\r\ntwo\n\nthr\u{e9}e\rlast".utf8))
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        var lines: [String] = []
        for try await line in FileHandle(forReadingAtPath: path)!.bytes.lines { lines.append(line) }
        S("async.file.lines", lines.joined(separator: "|"))
        let (bytes, response) = try await URLSession.shared.bytes(from: URL(string: "data:text/plain,a%0Ab")!)
        var read: [String] = []
        for try await line in bytes.lines { read.append(line) }
        S("async.url.lines", "\(read.joined(separator: "|")) \(response.mimeType ?? "")")
        done.signal()
    }
    S("async.done", done.wait(timeout: .now() + 10) == .success)
    try? FileManager.default.removeItem(atPath: path)
}

func predicates() {
    S("predicates.fullUserName", NSFullUserName())
    let files: NSArray = [["type": "public.png"], ["type": "public.jpeg"]]
    for format in ["SUBQUERY(SELF, $f, $f.type UTI-CONFORMS-TO 'public.image').@count > 1", "SUBQUERY(SELF, $f, $f.type UTI-EQUALS 'public.png').@count == 1",
                   "ANY type uti-conforms-to 'public.data'"] {
        let predicate = NSPredicate(format: format)
        S("predicates.\(format)", "\(predicate.predicateFormat) \(predicate.evaluate(with: files))")
    }
}

func markdownRuns(_ s: AttributedString) -> String {
    s.runs.map { run in
        var parts = ["'\(String(s[run.range].characters))'"]
        if let v = run.link { parts.append("link=\(v.absoluteString)") }
        if let v = run.imageURL { parts.append("image=\(v.absoluteString)") }
        if let v = run.alternateDescription { parts.append("alt=\(v)") }
        if let v = run.languageIdentifier { parts.append("lang=\(v)") }
        if let v = run.inlinePresentationIntent { parts.append("inline=\(v.rawValue)") }
        if #available(macOS 26.0, *), let v = run.listItemDelimiter { parts.append("delimiter=\(v)") }
        if let v = run.inflect { parts.append("inflect=\(v)") }
        if let v = run.morphology { parts.append("morphology=\(String(describing: v.number)) \(String(describing: v.partOfSpeech))") }
        if let v = run.presentationIntent { parts.append("block=\(v.debugDescription) count=\(v.count) valid=\(v.isValid) indent=\(v.indentationLevel)") }
        if let v = run.markdownSourcePosition { parts.append("source=\(v.startLine):\(v.startColumn)-\(v.endLine):\(v.endColumn)") }
        return parts.joined(separator: " ")
    }.joined(separator: " | ")
}

struct Rainbow: CodableAttributedStringKey, MarkdownDecodableAttributedStringKey {
    typealias Value = String
    static let name = "rainbow"
}
struct Times: CodableAttributedStringKey, MarkdownDecodableAttributedStringKey {
    typealias Value = Int
    static let name = "NSTimes"
    static let markdownName = "n"
}
struct Mine: AttributeScope {
    let rainbow: Rainbow
    let times: Times
    let foundation: AttributeScopes.FoundationAttributes
}

func markdown() {
    let sources = ["a *b* **c** `f` [l](u \"T\") ![i](p)", "# H1\n\ntext\n- a\n- b\n  1. c\n\n> q\n\n```swift\nx\n```\n\n---",
                   "|a|b|\n|:-:|--:|\n|c|d|", "^[they](inflect: true, morphology: {number: 'other', partOfSpeech: 'noun'})", "", "<b>x</b>"]
    for (n, source) in sources.enumerated() {
        do { S("markdown.\(n)", markdownRuns(try AttributedString(markdown: source))) }
        catch { S("markdown.\(n)", "error \((error as NSError).code)") }
    }
    var options = AttributedString.MarkdownParsingOptions()
    S("markdown.defaults", "\(options.allowsExtendedAttributes) \(options.interpretedSyntax) \(options.failurePolicy) \(options.languageCode ?? "-") \(options.appliesSourcePositionAttributes)")
    S("markdown.raw", "\(options.interpretedSyntax.rawValue) \(AttributedString.MarkdownParsingOptions.InterpretedSyntax(rawValue: 2)!) \(AttributedString.MarkdownParsingOptions.FailurePolicy(rawValue: 1)!)")
    options.appliesSourcePositionAttributes = true
    options.languageCode = "fr"
    let positioned = try! AttributedString(markdown: "é *ü* z", options: options)
    S("markdown.positions", markdownRuns(positioned))
    for run in positioned.runs {
        if let p = run.markdownSourcePosition {
            let source = "é *ü* z"
            S("markdown.range.\(p.startColumn)", Range(p, in: source).map { String(source[$0]) })
            S("markdown.nsrange.\(p.startColumn)", NSRange(p, in: source).map { "\($0.location),\($0.length)" })
            // key order aside: the overlay's encoder sorts digits as numbers
            let coded = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
            let offsets = ["startOffsets", "endOffsets"].map { name in
                let o = coded[name] as! [String: Int]
                return "\(o["utf8"]!) \(o["utf8NextCodePoint"]!) \(o["utf16"]!) \(o["utf16CurrentCodePointLength"]!)"
            }
            S("markdown.position.offsets.\(p.startColumn)", offsets.joined(separator: " / "))
        }
    }
    let inline = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    S("markdown.inline", markdownRuns(try! AttributedString(markdown: "# a\n\n*b*  c", options: inline)))
    S("markdown.data", markdownRuns(try! AttributedString(markdown: Data("**d**".utf8), baseURL: URL(string: "https://h.example/"))))
    S("markdown.base", markdownRuns(try! AttributedString(markdown: "[l](rel)", baseURL: URL(string: "https://h.example/x/"))))
    let custom = "^[x](rainbow: 'extreme', n: 3, inflect: true) ^[y](other: 1)"
    let extended = AttributedString.MarkdownParsingOptions(allowsExtendedAttributes: true)
    let mine = try! AttributedString(markdown: custom, including: Mine.self, options: extended)
    S("markdown.custom", mine.runs.map { "'\(String(mine[$0.range].characters))' \($0[Rainbow.self] ?? "-") \($0[Times.self] ?? -1) \($0.inflect != nil)" }.joined(separator: " | "))
    S("markdown.unscoped", markdownRuns(try! AttributedString(markdown: custom, options: extended)))
    S("markdown.bad", errorOf { try AttributedString(markdown: "^[x](nope)", options: extended) })
    var partial = extended
    partial.failurePolicy = .returnPartiallyParsedIfPossible
    S("markdown.partial", Result { try AttributedString(markdown: "a ^[x](nope) tail", options: partial) }.map { String($0.characters) }.mapError { NSError(domain: ($0 as NSError).domain, code: ($0 as NSError).code) })
    let ns = try! NSAttributedString(markdown: "*n*")
    S("markdown.ns", "\(ns.string) \(ns.attribute(NSAttributedString.Key("NSInlinePresentationIntent"), at: 0, effectiveRange: nil) ?? "-")")
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("pear-fnd-\(getpid()).md")
    try! Data("_f_".utf8).write(to: file)
    S("markdown.file", markdownRuns(try! AttributedString(contentsOf: file)))
    try? FileManager.default.removeItem(at: file)

    let list = PresentationIntent(.unorderedList, identity: 1)
    let item = PresentationIntent(.listItem(ordinal: 2), identity: 2, parent: list)
    let paragraph = PresentationIntent(.paragraph, identity: 3, parent: item)
    S("intent.made", "\(paragraph.debugDescription) \(paragraph.count) \(paragraph.indentationLevel)")
    S("intent.components", paragraph.components.map { "\($0.identity):\($0.kind)" }.joined(separator: " "))
    S("intent.item", paragraph.components[1].debugDescription)
    S("intent.types", PresentationIntent(types: paragraph.components) == paragraph)
    S("intent.invalid", PresentationIntent(.tableCell(columnIndex: 0), identity: 1).isValid)
    let kinds: [PresentationIntent.Kind] = [.paragraph, .header(level: 2), .orderedList, .unorderedList, .listItem(ordinal: 4), .codeBlock(languageHint: "c"), .codeBlock(languageHint: nil),
                                            .blockQuote, .thematicBreak, .table(columns: [.init(alignment: .right)]), .tableHeaderRow, .tableRow(rowIndex: 5), .tableCell(columnIndex: 6)]
    for (n, kind) in kinds.enumerated() {
        S("intent.kind.\(n)", String(data: try! sorted().encode(kind), encoding: .utf8)! + " " + kind.debugDescription)
    }
    S("intent.json", String(data: try! sorted().encode(paragraph), encoding: .utf8))
    S("intent.decoded", (try! JSONDecoder().decode(PresentationIntent.self, from: JSONEncoder().encode(paragraph))) == paragraph)
    let bridged = paragraph as __NSPresentationIntent
    S("intent.bridged", "\(bridged.identity) \(bridged.intentKind.rawValue) \(bridged.parent?.identity ?? 0) \(bridged.parent?.ordinal ?? 0) \(bridged.indentationLevel)")
    S("intent.back", (bridged as PresentationIntent) == paragraph)
    var held = AttributedString("p")
    held.presentationIntent = paragraph
    let round = AttributedString(NSAttributedString(held))
    S("intent.attribute", round.presentationIntent == paragraph)
    S("intent.attributeJSON", String(data: try! sorted().encode(held), encoding: .utf8))
}

func errorOf(_ body: () throws -> AttributedString) -> String {
    do { return markdownRuns(try body()) }
    catch { return "error \((error as NSError).domain) \((error as NSError).code)" }
}

func sorted() -> JSONEncoder {
    let e = JSONEncoder()
    e.outputFormatting = .sortedKeys
    return e
}

// MARK: - API newer than the 5.3 overlay that programs import (ours/port/swift/Names, Localized, Measurements)

private func localizedRuns(_ s: AttributedString) -> String {
    s.runs.map { run in
        var parts = [String(s[run.range].characters)]
        if let language = run.languageIdentifier { parts.append("lang=\(language)") }
        if let intent = run.inlinePresentationIntent { parts.append("intent=\(intent.rawValue)") }
        if let number = run.localizedNumericArgument { parts.append("number=\(number)") }
        if let index = run.replacementIndex { parts.append("index=\(index)") }
        return parts.joined(separator: " ")
    }.joined(separator: " | ")
}

private nonisolated(unsafe) var lineNumber = 0
private func line(_ items: Any...) {
    lineNumber += 1
    print("\(lineNumber) " + items.map { "\($0)".replacingOccurrences(of: "\n", with: "\\n") }.joined(separator: " "))
}

@available(macOS 26, *)
func names() {

    line("fo:", AttributedString.FormattingOptions.applyReplacementIndexAttribute.rawValue)
    line("io:", AttributedString.InterpolationOptions.insertAttributesWithoutMerging.rawValue)
    let a: String.LocalizationValue = "n \(placeholder: .int) s \(placeholder: .object) d \(placeholder: .double) u \(placeholder: .uint) f \(placeholder: .float)"
    line("ph:", String(localized: a))
    var o = String.LocalizationOptions()
    o.replacements = [5, "x" as NSString, 1.5, UInt(7), Float(2.5)]
    line("phr:", String(localized: a, options: o))
    for p in [String.LocalizationValue.Placeholder.int, .uint, .float, .double, .object] {
        line("pj:", String(data: try! JSONEncoder().encode([p]), encoding: .utf8)!)
    }
    line("dv:", String(localized: "some.key", defaultValue: "Default \(3) value"))
    var src = AttributedString("bold")
    src.inlinePresentationIntent = .stronglyEmphasized
    var outer = AttributedString(localized: "x \(src) y \(2)")
    line("as:", localizedRuns(outer))
    outer = AttributedString(localized: "x **\(src)** *\(src)* y")
    line("as2:", localizedRuns(outer))
    outer = AttributedString(localized: "x **\(src, options: .insertAttributesWithoutMerging)** y")
    line("as3:", localizedRuns(outer))
    outer = AttributedString(localized: "i \(7) j \("q")", options: .applyReplacementIndexAttribute)
    line("as4:", localizedRuns(outer))
    outer = AttributedString(localized: "k.k", defaultValue: "*d* \(1)")
    line("as5:", localizedRuns(outer))
    line("fmt:", String(localized: "p \(0.5, format: .percent) q \(12345, format: .number)"))

    var pn = PersonNameComponents(namePrefix: "Dr.", givenName: "Ada", middleName: "B", familyName: "King", nameSuffix: "Jr.", nickname: "ad")
    line("pn:", pn.formatted())
    line("pn2:", pn)
    pn = try! PersonNameComponents("Mr. John Quincy Adams Jr.")
    line("pnp:", pn)
    for s in ["", "Plato", "Smith, John", "毛泽东"] {
        do { line("pnp:", s, try PersonNameComponents(s)) } catch { line("pne:", s, error) }
    }

    for s in ["http://a b/c d?q=1 2#f g", "http://exa%mple.com", "http://[::1]:x/", "", "http://ünï.com/ü", "a://b:99999999999/"] {
        line("url:", s, URL(string: s, encodingInvalidCharacters: true)?.absoluteString ?? "nil", "|", URL(string: s, encodingInvalidCharacters: false)?.absoluteString ?? "nil")
    }
    var c = URLComponents(string: "http://%C3%BC.com/p")!
    line("eh:", c.encodedHost ?? "nil", c.host ?? "nil", URL(string: "http://ünï.com:80/")!.absoluteString)
    c.host = "a b.ü"
    line("eh2:", c.encodedHost ?? "nil")
    line("home:", URL.homeDirectory.absoluteString)
    line("as:", URL.applicationSupportDirectory.absoluteString)
    line("comp:", URL(filePath: "/a").appending(components: "b", "c d", "e/f").absoluteString)
    line("comp2:", URL(string: "http://x.com/q")!.appending(components: "b", "c", directoryHint: .isDirectory).absoluteString)
    line("urlf:", URL(string: "https://u:pw@www.example.com:8/a%20b/?q=1#f")!.formatted())
    line("urlf2:", URL(filePath: "/tmp/a b/").formatted())
    line("urlfor:", try! URL(for: .documentDirectory, in: .userDomainMask).absoluteString)
    line("urlfor2:", try! URL(for: .cachesDirectory, in: .localDomainMask, appropriateFor: nil, create: false).absoluteString)

    let fh: FileHandle = {
        FileManager.default.createFile(atPath: "/tmp/pear-parity-handle", contents: Data("hello".utf8))
        return FileHandle(forUpdatingAtPath: "/tmp/pear-parity-handle")!
    }()
    line("fh:", try! fh.offset(), try! fh.readToEnd()?.count as Any, try! fh.readToEnd() as Any, try! fh.seekToEnd(), try! fh.offset())
    try! fh.close()
    do { _ = try fh.offset() } catch { line("fhe:", (error as NSError).domain) }

    line("idx:", IndexSet(integersIn: RangeSet([1..<3, 7..<9]))?.map { $0 } as Any)
    line("idx2:", IndexSet(integersIn: RangeSet([-3 ..< 2]))?.map { $0 } as Any)

    for id in ["en_US@rg=gbzzzz;calendar=buddhist", "zh-Hant-TW", "sr_Latn_RS", "de_DE_POSIX", "en-US-u-ca-gregory"] {
        line("loc:", id, Locale.identifier(.icu, from: id), Locale.identifier(.bcp47, from: id), Locale.identifier(.cldr, from: id))
        let l = Locale(identifier: id)
        line("loc2:", l.identifier(.icu), l.identifier(.bcp47), l.identifier(.cldr))
    }

    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    let t = Date(timeIntervalSinceReferenceDate: 0) + 30 * 86400
    line("dates:", Array(cal.dates(byAdding: .month, value: 1, startingAt: t).prefix(4)))
    line("dates2:", Array(cal.dates(byAdding: .day, value: 2, startingAt: t, in: t ..< t + 7 * 86400)))
    line("dates3:", Array(cal.dates(byAdding: .hour, value: 10, startingAt: t, wrappingComponents: true).prefix(4)))
    line("stride:", t.distance(to: t + 5), t.advanced(by: 2), Array(stride(from: t, to: t + 3, by: 1)).count)

    for (loc, v) in [("en_US", 1234.5), ("ro_RO", 0.3), ("en_GB", 100.0)] {
        let l = Locale(identifier: loc)
        let m = Measurement(value: v, unit: UnitLength.meters)
        for w in [Measurement<UnitLength>.FormatStyle.UnitWidth.wide, .abbreviated, .narrow] {
            line("ml:", loc, m.formatted(.measurement(width: w).locale(l)), "|", m.formatted(.measurement(width: w, usage: .road).locale(l)), "|", m.formatted(.measurement(width: w, usage: .asProvided).locale(l)), "|", m.formatted(.measurement(width: w, usage: .person).locale(l)))
        }
        let temp = Measurement(value: 21.25, unit: UnitTemperature.celsius)
        line("mtf:", loc, Measurement(value: -3.456, unit: UnitTemperature.fahrenheit).formatted(.measurement().locale(l)), "|", Measurement(value: 100, unit: UnitTemperature.celsius).formatted(.measurement(usage: .person).locale(l)))
        line("mt:", loc, temp.formatted(.measurement().locale(l)), "|", temp.formatted(.measurement(usage: .weather, hidesScaleName: true).locale(l)), "|", temp.formatted(.measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2))).locale(l)))
        let e = Measurement(value: 900, unit: UnitEnergy.kilojoules)
        line("me:", loc, e.formatted(.measurement(width: .abbreviated).locale(l)), "|", e.formatted(.measurement(width: .wide, usage: .workout).locale(l)), "|", e.formatted(.measurement(width: .wide, usage: .food).locale(l)))
        line("mo:", loc, Measurement(value: 80, unit: UnitMass.kilograms).formatted(.measurement(width: .abbreviated, usage: .personWeight).locale(l)),
              Measurement(value: 2.5, unit: UnitSpeed.metersPerSecond).formatted(.measurement(width: .abbreviated).locale(l)),
              Measurement(value: 2.5, unit: UnitDuration.hours).formatted(.measurement(width: .wide).locale(l)),
              Measurement(value: 1500, unit: UnitInformationStorage.bytes).formatted(.measurement(width: .abbreviated).locale(l)))
        line("tl:", UnitTemperature(forLocale: l, usage: .weather).symbol)
    }
    line("mdef:", Measurement(value: 5, unit: UnitLength.miles).formatted())
    line("mnm:", Locale.current.identifier, Measurement(value: 5, unit: UnitMass.grams).formatted())
    let st = Measurement<UnitLength>.FormatStyle(width: .wide, locale: Locale(identifier: "en_US"), usage: .road)
    line("mcod:", String(data: try! JSONEncoder().encode(st), encoding: .utf8)!.count)

    let names: [(String, Notification.Name)] = [("undo", UndoManager.DidUndoChangeMessage.name), ("redo", UndoManager.DidRedoChangeMessage.name),
        ("open", UndoManager.DidOpenUndoGroupMessage.name), ("close", UndoManager.DidCloseUndoGroupMessage.name), ("will", UndoManager.WillCloseUndoGroupMessage.name)]
    for (k, n) in names { line("um:", k, n.rawValue) }
    MainActor.assumeIsolated {
        let n = Notification(name: UndoManager.DidUndoChangeMessage.name, object: nil, userInfo: [NSUndoManagerGroupIsDiscardableKey: true])
        line("um2:", UndoManager.DidUndoChangeMessage.makeMessage(n)?.groupIsDiscardable as Any)
        line("um3:", UndoManager.DidUndoChangeMessage.makeMessage(Notification(name: n.name))?.groupIsDiscardable as Any)
        let back = UndoManager.DidCloseUndoGroupMessage.makeNotification(.init(groupIsDiscardable: false))
        line("um4:", back.name.rawValue, back.userInfo as Any)
    }

}

let sections: [String: () -> Void] = ["names": { if #available(macOS 26, *) { names() } }, "markdown": markdown, "predicates": predicates, "asynchronous": asynchronous, "formats": formats, "finder": finder, "applications": applications, "strings": strings, "bridging": bridging, "values": values, "coding": coding,
                                      "system": system, "modern": modern,
                                      "attributed": attributed, "resources": resources]
if CommandLine.arguments.count < 2 {
    print(["strings", "bridging", "values", "coding", "system", "modern", "attributed", "resources", "applications", "finder", "formats", "asynchronous", "predicates", "markdown", "names"].joined(separator: " "))
} else {
    // where Foundation came from, on stderr as foundation_parity does
    let image = String(cString: class_getImageName(Bundle.self)!)
    FileHandle.standardError.write("foundation \(image)\n".data(using: .utf8)!)
    setvbuf(stdout, nil, _IONBF, 0)
    sections[CommandLine.arguments[1]]!()
}
