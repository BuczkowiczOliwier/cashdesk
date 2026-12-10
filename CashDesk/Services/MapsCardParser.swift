import Foundation

/// Company data recognised in text copied from Google Maps or Apple Maps.
struct MapsCard: Equatable {
    var name = ""
    var address = ""
    var city = ""
    /// Normalised: „+48 600 123 456” (mobile) or „+48 17 123 45 67” (landline).
    var phone = ""
    var website = ""
    var mapsURL = ""
    var industry = ""

    /// Nothing usable was found.
    var isEmpty: Bool {
        [name, address, phone, website, mapsURL].allSatisfy { $0.isEmpty }
    }

    /// Only a map link (e.g. a short Google link) – the rest must be looked up online or typed in.
    var needsLookup: Bool { !mapsURL.isEmpty && name.isEmpty }
}

/// Turns a copied map card (or just a map link) into `MapsCard`. Pure and deterministic – unit tested.
///
/// Rules (in this order of trust):
/// - phone: Polish numbers (+48 123 456 789, 123-456-789, 12 345 67 89, 0048…) → normalised,
/// - links: the first link that is not a map link is the website; a map link is kept separately,
/// - address: a line with a postal code `00-000` (joined with the street line above it)
///   or a line starting with ul./al./pl./os.,
/// - name: the first sensible line that is not a phone, address, link, rating, opening hours,
///   category („Pizzeria · $$”) or a button label of the map app.
enum MapsCardParser {
    static func parse(_ text: String) -> MapsCard {
        var card = MapsCard()
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: "\u{200E}", with: "").replacingOccurrences(of: "\u{200F}", with: "").trimmed }
            .filter { !$0.isEmpty }

        // Links first – a link line is never a name or an address.
        var websiteCandidates: [URL] = []
        for url in links(in: text) {
            if isMapsLink(url) {
                if card.mapsURL.isEmpty { card.mapsURL = url.absoluteString }
            } else if !isIgnoredLink(url) {
                websiteCandidates.append(url)
            }
        }
        if let site = websiteCandidates.first { card.website = displayWebsite(site) }

        if let mapsURL = URL(string: card.mapsURL) {
            let fromLink = parseMapsURL(mapsURL)
            card.name = fromLink.name
            card.address = fromLink.address
            card.city = fromLink.city
        }

        var usedLines = Set<Int>()
        for (index, line) in lines.enumerated() where isLinkLine(line) {
            usedLines.insert(index)
        }

        for (index, line) in lines.enumerated() where !usedLines.contains(index) {
            if let phone = firstPhone(in: line) {
                if card.phone.isEmpty { card.phone = phone }
                if isMostlyPhone(line) { usedLines.insert(index) }
            }
        }

        if card.phone.isEmpty, let phone = detectedPhone(in: text) { card.phone = phone }

        if let found = findAddress(in: lines, excluding: usedLines) {
            // The visible lines win over the link parameters (that is what the user sees on the card).
            card.address = found.address
            if !found.city.isEmpty { card.city = found.city }
            usedLines.formUnion(found.lines)
        } else if card.address.isEmpty, let detected = detectedAddress(in: lines, excluding: usedLines) {
            card.address = lines[detected]
            card.city = city(fromAddress: card.address)
            usedLines.insert(detected)
        }

        // Category („Pizzeria · $$” / „Fryzjer”) right after the rating – used as the industry.
        for (index, line) in lines.enumerated() where !usedLines.contains(index) {
            if let category = category(in: line) {
                card.industry = category
                break
            }
        }

        if card.name.isEmpty {
            for (index, line) in lines.enumerated() where !usedLines.contains(index) && isNameCandidate(line) {
                card.name = cleanName(line)
                break
            }
        }
        if card.website.isEmpty, card.name.isEmpty, card.phone.isEmpty, card.address.isEmpty, card.mapsURL.isEmpty {
            return MapsCard()
        }
        return card
    }

    // MARK: Links

    /// google.com/maps…, maps.google.*, maps.app.goo.gl, goo.gl/maps, maps.apple.com.
    static func isMapsLink(_ url: URL) -> Bool {
        let host = (url.host ?? "").lowercased().replacingOccurrences(of: "www.", with: "")
        let path = url.path.lowercased()
        if host == "maps.app.goo.gl" || host == "maps.apple.com" || host.hasPrefix("maps.google.") { return true }
        if host == "goo.gl" && path.hasPrefix("/maps") { return true }
        if (host.hasPrefix("google.") || host == "g.page") && (path.hasPrefix("/maps") || host == "g.page") { return true }
        return false
    }

    /// Links that are never a company website (search engines, social share links of the map app).
    private static func isIgnoredLink(_ url: URL) -> Bool {
        let host = (url.host ?? "").lowercased().replacingOccurrences(of: "www.", with: "")
        return host.hasPrefix("google.") && !url.path.lowercased().hasPrefix("/maps")
    }

    /// Every link in the text, in order. Bare domains („pizzeriaroma.pl”) count as links too.
    /// On macOS `NSDataDetector` adds what the rules might miss; both go through the same checks.
    static func links(in text: String) -> [URL] {
        var result: [URL] = []
        var seen = Set<String>()
        let range = NSRange(text.startIndex..., in: text)
        var ranges = linkRegex.matches(in: text, range: range).map(\.range)
        #if canImport(Darwin)
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let detected = detector.matches(in: text, range: range).map(\.range)
            ranges += detected.filter { candidate in !ranges.contains { NSIntersectionRange($0, candidate).length > 0 } }
            ranges.sort { $0.location < $1.location }
        }
        #endif
        for matchRange in ranges {
            guard let swiftRange = Range(matchRange, in: text) else { continue }
            var raw = String(text[swiftRange])
            while let last = raw.last, ".,;:)]}>!?\"'".contains(last) { raw.removeLast() }
            // An e-mail address is not a website („@” before the path; Google links have „/@50.0,22.0”).
            let hostPart = raw.lowercased().replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
            if hostPart.split(separator: "/", maxSplits: 1).first?.contains("@") ?? false { continue }
            let withScheme = raw.lowercased().hasPrefix("http") ? raw : "https://" + raw
            guard let url = URL(string: withScheme), let host = url.host, host.contains(".") else { continue }
            // „4.7” or „ul.Długa” are not domains: the last label must be letters.
            guard let tld = host.split(separator: ".").last, tld.count >= 2, tld.allSatisfy(\.isLetter) else { continue }
            if seen.insert(url.absoluteString).inserted { result.append(url) }
        }
        return result
    }

    private static let linkRegex = try! NSRegularExpression(
        pattern: #"(?<![\w@.-])(?:https?://[^\s<>"]+|(?:www\.)?(?:[a-z0-9-]+\.)+(?:pl|com|eu|net|org|info|biz|io|app|site|online|store|shop|me|co|de|uk)(?:/[^\s<>"]*)?)"#,
        options: [.caseInsensitive]
    )

    // MARK: NSDataDetector fallbacks (macOS)

    /// A phone number found by the system detector, accepted only if it is a valid Polish number.
    private static func detectedPhone(in text: String) -> String? {
        #if canImport(Darwin)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.phoneNumber.rawValue) else { return nil }
        for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            if let number = match.phoneNumber, let phone = normalizePhone(number) { return phone }
        }
        #endif
        return nil
    }

    /// The first line the system detector sees as an address (when no Polish rule matched).
    private static func detectedAddress(in lines: [String], excluding used: Set<Int>) -> Int? {
        #if canImport(Darwin)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.address.rawValue) else { return nil }
        for (index, line) in lines.enumerated() where !used.contains(index) {
            if detector.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil { return index }
        }
        #endif
        return nil
    }

    private static func isLinkLine(_ line: String) -> Bool {
        let words = line.split(separator: " ")
        guard words.count <= 2 else { return false }
        return !links(in: line).isEmpty && !line.contains("@") && firstPhone(in: line) == nil
    }

    /// „https://www.pizzeriaroma.pl/” → „pizzeriaroma.pl”; deeper paths are kept.
    static func displayWebsite(_ url: URL) -> String {
        var host = (url.host ?? "").lowercased()
        if host.hasPrefix("www.") { host.removeFirst(4) }
        var path = url.path
        if path == "/" { path = "" }
        let query = url.query.map { "?" + $0 } ?? ""
        return host + path + query
    }

    // MARK: Map links

    struct LinkData: Equatable {
        var name = ""
        var address = ""
        var city = ""
    }

    /// Apple Maps: `q`, `name`, `address` (and `ll`/`coordinate`, which hold no text).
    /// Google Maps: `/maps/place/Nazwa+Firmy/@…` or `?q=`. A short link carries nothing.
    static func parseMapsURL(_ url: URL) -> LinkData {
        var data = LinkData()
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String {
            (items.first { $0.name == name }?.value ?? "").replacingOccurrences(of: "+", with: " ").trimmed
        }
        let host = (url.host ?? "").lowercased()
        if host.contains("apple.com") {
            data.name = [value("name"), value("q")].first { !$0.isEmpty && !looksLikeCoordinates($0) } ?? ""
            data.address = value("address")
        } else {
            let parts = url.pathComponents
            if let index = parts.firstIndex(of: "place"), index + 1 < parts.count {
                data.name = (parts[index + 1].removingPercentEncoding ?? parts[index + 1])
                    .replacingOccurrences(of: "+", with: " ").trimmed
            } else {
                let query = value("q")
                if !looksLikeCoordinates(query) { data.name = query }
            }
        }
        // „Pizzeria Roma, ul. Długa 5, 35-001 Rzeszów” in a single parameter.
        if data.address.isEmpty, let comma = data.name.firstIndex(of: ","), postalRegex.firstMatch(in: data.name, range: NSRange(data.name.startIndex..., in: data.name)) != nil {
            data.address = String(data.name[data.name.index(after: comma)...]).trimmed
            data.name = String(data.name[..<comma]).trimmed
        }
        for country in [", Polska", ", Poland"] where data.address.hasSuffix(country) {
            data.address.removeLast(country.count)
        }
        if !data.address.isEmpty {
            data.city = city(fromAddress: data.address)
        }
        return data
    }

    private static func looksLikeCoordinates(_ text: String) -> Bool {
        text.range(of: #"^-?\d+(\.\d+)?,\s*-?\d+(\.\d+)?$"#, options: .regularExpression) != nil
    }

    // MARK: Phone

    private static let phoneRegex = try! NSRegularExpression(
        pattern: #"(?<![\d+])(?:(?:\+|00)\s?48[\s.-]?)?\(?\d{2,3}\)?(?:[\s.-]?\d){6,7}(?!\d)"#
    )

    /// Mobile prefixes in Poland – written 3-3-3; every other number is a landline 2-3-2-2.
    private static let mobilePrefixes: Set<String> = ["45", "50", "51", "53", "57", "60", "66", "69", "72", "73", "78", "79", "88"]

    static func firstPhone(in text: String) -> String? {
        let range = NSRange(text.startIndex..., in: text)
        for match in phoneRegex.matches(in: text, range: range) {
            guard let swiftRange = Range(match.range, in: text) else { continue }
            if let phone = normalizePhone(String(text[swiftRange])) { return phone }
        }
        return nil
    }

    /// „+48 123-456-789”, „0048 12 345 67 89”, „(12) 345 67 89” → normalised; anything that is not
    /// exactly 9 national digits → `nil` (postal codes, NIP, opening hours, ratings).
    static func normalizePhone(_ raw: String) -> String? {
        var digits = raw.filter(\.isNumber)
        let hasCountry = raw.trimmed.hasPrefix("+48") || raw.trimmed.hasPrefix("0048") || raw.trimmed.hasPrefix("+ 48")
        if hasCountry {
            if digits.hasPrefix("0048") { digits.removeFirst(4) } else if digits.hasPrefix("48") { digits.removeFirst(2) }
        } else if digits.count == 11, digits.hasPrefix("48") {
            digits.removeFirst(2)
        }
        guard digits.count == 9, digits.first != "0" else { return nil }
        let chars = Array(digits)
        func part(_ from: Int, _ to: Int) -> String { String(chars[from..<to]) }
        if mobilePrefixes.contains(part(0, 2)) {
            return "+48 \(part(0, 3)) \(part(3, 6)) \(part(6, 9))"
        }
        return "+48 \(part(0, 2)) \(part(2, 5)) \(part(5, 7)) \(part(7, 9))"
    }

    /// The line is the number itself (perhaps with a label like „Telefon:”), not a sentence with one.
    private static func isMostlyPhone(_ line: String) -> Bool {
        let letters = line.filter(\.isLetter).count
        return letters <= 10
    }

    // MARK: Address

    private static let postalRegex = try! NSRegularExpression(pattern: #"(?<!\d)\d{2}-\d{3}(?!\d)"#)
    private static let streetPrefixes = ["ul.", "ul ", "al.", "al ", "aleja ", "aleje ", "pl.", "plac ", "os.", "osiedle ", "rynek "]

    private static func isStreetLine(_ line: String) -> Bool {
        let lower = line.lowercased()
        return streetPrefixes.contains { lower.hasPrefix($0) }
    }

    private static func hasPostalCode(_ line: String) -> Bool {
        postalRegex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
    }

    /// „Długa 5”, „Rynek 12/3” – a street-like line without a prefix (Apple Maps splits address lines).
    private static func looksLikeStreetWithNumber(_ line: String) -> Bool {
        line.range(of: #"^[\p{L}][\p{L} .'-]+\s\d+[a-zA-Z]?(/\d+[a-zA-Z]?)?$"#, options: .regularExpression) != nil
    }

    private static func findAddress(in lines: [String], excluding used: Set<Int>) -> (address: String, city: String, lines: Set<Int>)? {
        for (index, line) in lines.enumerated() where !used.contains(index) && hasPostalCode(line) {
            var parts = [stripAddressLabel(line)]
            var taken: Set<Int> = [index]
            if index > 0, !used.contains(index - 1), !hasPostalCode(lines[index - 1]),
               isStreetLine(lines[index - 1]) || (looksLikeStreetWithNumber(lines[index - 1]) && !parts[0].contains(",")) {
                parts.insert(lines[index - 1], at: 0)
                taken.insert(index - 1)
            }
            // Apple Maps adds the country on the next line.
            if index + 1 < lines.count, ["polska", "poland"].contains(lines[index + 1].lowercased()) {
                taken.insert(index + 1)
            }
            let address = parts.joined(separator: ", ")
            return (address, city(fromAddress: address), taken)
        }
        for (index, line) in lines.enumerated() where !used.contains(index) && isStreetLine(line) {
            let address = stripAddressLabel(line)
            return (address, city(fromAddress: address), [index])
        }
        return nil
    }

    private static func stripAddressLabel(_ line: String) -> String {
        for label in ["Adres:", "Address:", "Adres "] where line.hasPrefix(label) {
            return String(line.dropFirst(label.count)).trimmed
        }
        return line
    }

    /// The city after the postal code: „ul. Długa 5, 35-001 Rzeszów” → „Rzeszów”.
    static func city(fromAddress address: String) -> String {
        let range = NSRange(address.startIndex..., in: address)
        guard let match = postalRegex.firstMatch(in: address, range: range),
              let swiftRange = Range(match.range, in: address) else { return "" }
        let rest = address[swiftRange.upperBound...]
        let city = rest.split(separator: ",").first.map(String.init)?.trimmed ?? ""
        return city.lowercased() == "polska" ? "" : city
    }

    // MARK: Name

    private static let noiseWords: Set<String> = [
        "trasa", "wskazówki", "wskazowki", "zapisz", "w pobliżu", "w poblizu", "wyślij na telefon", "udostępnij",
        "udostepnij", "przegląd", "przeglad", "opinie", "informacje", "menu", "zadzwoń", "zadzwon", "strona internetowa",
        "witryna", "rezerwuj", "zamów online", "zamow online", "sugeruj zmianę", "zgłoś problem", "polska", "poland",
        "directions", "save", "nearby", "share", "overview", "reviews", "about", "call", "website", "godziny",
        "godziny otwarcia", "otwórz w mapach", "zdjęcia", "zdjecia", "więcej", "wiecej", "plus code"
    ]

    private static let hoursPrefixes = [
        "otwarte", "zamknięte", "zamkniete", "zamknięcie", "otwarcie", "czynne", "nieczynne", "całodobowo",
        "open", "closed", "opens", "closes", "tymczasowo", "wkrótce", "pon", "wt", "śr", "czw", "pt", "sob", "niedz"
    ]

    private static func isNameCandidate(_ line: String) -> Bool {
        let lower = line.lowercased()
        guard line.count >= 2, line.count <= 90, line.contains(where: \.isLetter) else { return false }
        if noiseWords.contains(lower) { return false }
        if isRating(line) { return false }
        if hoursPrefixes.contains(where: { lower.hasPrefix($0 + " ") || lower.hasPrefix($0 + "⋅") || lower.hasPrefix($0 + "·") || lower == $0 }) { return false }
        if line.contains("·") || line.contains("⋅") || line.contains("•") { return false }
        if hasPostalCode(line) || isStreetLine(line) { return false }
        if firstPhone(in: line) != nil { return false }
        if !links(in: line).isEmpty && line.split(separator: " ").count <= 2 { return false }
        if line.contains("@") { return false }
        // Plus Code („2CFV+3J Rzeszów”).
        if line.range(of: #"^[23456789CFGHJMPQRVWX]{4,8}\+[23456789CFGHJMPQRVWX]{2,3}"#, options: .regularExpression) != nil { return false }
        if lower.hasPrefix("plus code") || lower.hasPrefix("kod plus") { return false }
        return true
    }

    /// „4,7”, „4,7 ★★★★★ (123)”, „(1 234)”, „4.7(89)”, „★★★★☆ 312 opinii”.
    private static func isRating(_ line: String) -> Bool {
        if line.contains("★") || line.contains("☆") { return true }
        if line.range(of: #"^\d[,.]\d(\s*\(?[\d\s  ]*\)?)?$"#, options: .regularExpression) != nil { return true }
        if line.range(of: #"^\(?[\d\s  ]+\)?$"#, options: .regularExpression) != nil { return true }
        let lower = line.lowercased()
        return lower.range(of: #"^\d[,.]?\d*\s*(opinii|opinie|opinia|recenzji|reviews?)"#, options: .regularExpression) != nil
            || lower.range(of: #"^\d+\s*(opinii|opinie|opinia|recenzji|reviews?)$"#, options: .regularExpression) != nil
    }

    /// „Pizzeria · $$” → „Pizzeria”; „Fryzjer · ul. Długa 5” → „Fryzjer”.
    private static func category(in line: String) -> String? {
        let separators: [Character] = ["·", "⋅", "•"]
        guard let separator = line.first(where: { separators.contains($0) }) else { return nil }
        let first = line.split(separator: separator).first.map(String.init)?.trimmed ?? ""
        let lower = first.lowercased()
        guard !first.isEmpty, first.count <= 40, first.contains(where: \.isLetter), !isRating(first),
              !hoursPrefixes.contains(where: { lower.hasPrefix($0) }) else { return nil }
        if first.allSatisfy({ "$€".contains($0) || $0.isWhitespace }) { return nil }
        return first
    }

    private static func cleanName(_ line: String) -> String {
        var name = line
        for prefix in ["Nazwa:", "Firma:"] where name.hasPrefix(prefix) {
            name = String(name.dropFirst(prefix.count))
        }
        return name.trimmed
    }
}

/// Finds clients that are probably the same company (same phone or a very similar name).
enum DuplicateDetector {
    /// The last 9 digits – „+48 600-100-200” and „600 100 200” are the same number.
    static func phoneKey(_ phone: String) -> String {
        let digits = phone.filter(\.isNumber)
        return digits.count >= 9 ? String(digits.suffix(9)) : ""
    }

    private static let legalForms = ["sp. z o.o.", "sp z oo", "sp. j.", "sp.j.", "s.c.", "sc", "s.a.", "spółka cywilna", "spółka jawna", "p.h.u.", "phu", "f.h.u.", "fhu", "ppuh", "firma"]

    /// Lowercase, no diacritics, no legal form, no punctuation: „PIZZERIA Roma s.c.” → „pizzeria roma”.
    static func nameKey(_ name: String) -> String {
        var key = ClientQuery.normalize(name)
        for form in legalForms {
            let normalizedForm = ClientQuery.normalize(form)
            if key.hasSuffix(" " + normalizedForm) { key.removeLast(normalizedForm.count + 1) }
            if key.hasPrefix(normalizedForm + " ") { key.removeFirst(normalizedForm.count + 1) }
        }
        let cleaned = key.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(cleaned).split(separator: " ").joined(separator: " ")
    }

    static func isSimilarName(_ lhs: String, _ rhs: String) -> Bool {
        let left = nameKey(lhs), right = nameKey(rhs)
        guard !left.isEmpty, !right.isEmpty else { return false }
        if left == right { return true }
        let shorter = left.count <= right.count ? left : right
        let longer = left.count <= right.count ? right : left
        if shorter.count >= 6 && longer.contains(shorter) { return true }
        let distance = levenshtein(left, right)
        return longer.count >= 6 && Double(distance) / Double(longer.count) <= 0.15
    }

    static func duplicates(name: String, phone: String, in clients: [Client]) -> [Client] {
        let key = phoneKey(phone)
        return clients.filter { client in
            (!key.isEmpty && phoneKey(client.phone) == key) || isSimilarName(client.company, name)
        }
    }

    static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
