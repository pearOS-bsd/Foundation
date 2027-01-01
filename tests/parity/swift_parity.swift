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

let sections: [String: () -> Void] = ["applications": applications, "strings": strings, "bridging": bridging, "values": values, "coding": coding,
                                      "system": system, "modern": modern,
                                      "attributed": attributed, "resources": resources]
if CommandLine.arguments.count < 2 {
    print(["strings", "bridging", "values", "coding", "system", "modern", "attributed", "resources", "applications"].joined(separator: " "))
} else {
    // where Foundation came from, on stderr as foundation_parity does
    let image = String(cString: class_getImageName(Bundle.self)!)
    FileHandle.standardError.write("foundation \(image)\n".data(using: .utf8)!)
    setvbuf(stdout, nil, _IONBF, 0)
    sections[CommandLine.arguments[1]]!()
}
