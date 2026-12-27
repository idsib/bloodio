import Foundation

// ISO 639-1, common ISO 639-2 container tags and provider-specific regional aliases.
enum Languages {
    static let unknown = "__unknown__"
    static let options: [(code: String, label: String, tags: String)] = [
        ("af", "Afrikaans", "afr"), ("sq", "Albanian", "alb sqi"), ("am", "Amharic", "amh"),
        ("ar", "Arabic", "ara"), ("hy", "Armenian", "arm hye"), ("az", "Azerbaijani", "aze"),
        ("eu", "Basque", "baq eus"), ("be", "Belarusian", "bel"), ("bn", "Bengali", "ben"),
        ("bs", "Bosnian", "bos"), ("bg", "Bulgarian", "bul"), ("my", "Burmese", "bur mya"),
        ("ca", "Catalan", "cat"), ("zh", "Chinese", "chi zho"), ("zh-cn", "Chinese (Simplified)", "zhs chi-cn"),
        ("zh-tw", "Chinese (Traditional)", "zht chi-tw"), ("hr", "Croatian", "hrv"), ("cs", "Czech", "ces cze"),
        ("da", "Danish", "dan"), ("nl", "Dutch", "dut nld"), ("en", "English", "eng"), ("et", "Estonian", "est"),
        ("tl", "Filipino", "fil tgl"), ("fi", "Finnish", "fin"), ("fr", "French", "fra fre"),
        ("gl", "Galician", "glg"), ("ka", "Georgian", "geo kat"), ("de", "German", "deu ger"),
        ("el", "Greek", "ell gre"), ("gu", "Gujarati", "guj"), ("he", "Hebrew", "heb"),
        ("hi", "Hindi", "hin"), ("hu", "Hungarian", "hun"), ("is", "Icelandic", "ice isl"),
        ("id", "Indonesian", "ind"), ("ga", "Irish", "gle"), ("it", "Italian", "ita"), ("ja", "Japanese", "jpn"),
        ("kn", "Kannada", "kan"), ("kk", "Kazakh", "kaz"), ("km", "Khmer", "khm"), ("ko", "Korean", "kor"),
        ("lo", "Lao", "lao"), ("lv", "Latvian", "lav"), ("lt", "Lithuanian", "lit"), ("mk", "Macedonian", "mac mkd"),
        ("ms", "Malay", "may msa"), ("ml", "Malayalam", "mal"), ("mt", "Maltese", "mlt"), ("mr", "Marathi", "mar"),
        ("mn", "Mongolian", "mon"), ("ne", "Nepali", "nep"), ("no", "Norwegian", "nor"),
        ("pa", "Punjabi", "pan"), ("fa", "Persian", "fas per"), ("pl", "Polish", "pol"),
        ("pt", "Portuguese (Portugal)", "por pt-pt"), ("pt-br", "Portuguese (Brazil)", "br pob"),
        ("ro", "Romanian", "ron rum"), ("ru", "Russian", "rus"), ("sr", "Serbian", "srp"),
        ("si", "Sinhala", "sin"), ("sk", "Slovak", "slk slo"), ("sl", "Slovenian", "slv"),
        ("es", "Spanish", "spa"), ("es-419", "Spanish (Latin America)", "es-la es-lat"),
        ("sw", "Swahili", "swa"), ("sv", "Swedish", "swe"), ("ta", "Tamil", "tam"), ("te", "Telugu", "tel"),
        ("th", "Thai", "tha"), ("tr", "Turkish", "tur"), ("uk", "Ukrainian", "ukr"), ("ur", "Urdu", "urd"),
        ("uz", "Uzbek", "uzb"), ("vi", "Vietnamese", "vie"), ("cy", "Welsh", "cym wel"), ("zu", "Zulu", "zul"),
    ]

    private static let aliases = Dictionary(
        uniqueKeysWithValues: options.flatMap { option in
            option.tags.split(separator: " ").map { (String($0), option.code) }
        })
    private static let labels = Dictionary(uniqueKeysWithValues: options.map { ($0.code, $0.label) })
    private static let names: [(String, String)] = {
        var terms = [(String, String)]()
        for option in options where !option.code.contains("-") {
            terms.append((option.label.lowercased(), option.code))
            if option.code == "zh" { terms.append(("mandarin", "zh")) }
        }
        return terms.sorted { $0.0.count > $1.0.count }
    }()
    private static let countries: [String: String] = {
        let rows = [
            "ja:jp:jpn:japan", "ko:kr:kor:korea:south korea", "zh:cn:chn:china:tw:twn:taiwan",
            "fr:fr:fra:france", "de:de:deu:germany", "it:it:ita:italy", "es:es:esp:spain",
            "pt:pt:prt:portugal:br:bra:brazil", "ru:ru:rus:russia", "hi:in:ind:india", "tr:tr:tur:turkey",
            "pl:pl:pol:poland", "nl:nl:nld:netherlands", "sv:se:swe:sweden", "no:no:nor:norway",
            "da:dk:dnk:denmark", "fi:fi:fin:finland", "th:th:tha:thailand", "he:il:isr:israel",
            "cs:cz:cze", "ro:ro:rou:romania", "hu:hu:hun:hungary", "uk:ua:ukr:ukraine", "el:gr:grc:greece",
        ]
        return Dictionary(
            uniqueKeysWithValues: rows.flatMap { row in
                let parts = row.components(separatedBy: ":")
                return parts.dropFirst().map { ($0, parts[0]) }
            })
    }()

    static func original(_ language: String?, country: String?) -> String? {
        code(language) ?? countries[country?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""]
    }

    static func base(_ code: String) -> String { String(code.prefix { $0 != "-" }) }

    // Preference values may be human-readable labels. Container matching also recognizes mixed tags.
    static func code(_ input: String?, matching: Bool = false) -> String? {
        guard let input else { return nil }
        let raw = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().replacingOccurrences(
            of: "_", with: "-")
        guard !raw.isEmpty else { return nil }
        if let translated = aliases[raw] { return translated }
        if labels[raw] != nil { return raw }
        let text = raw.split { $0.isWhitespace || "-./".contains($0) }.joined(separator: " ")
        func has(_ terms: [String]) -> Bool { terms.contains { text.contains($0) } }
        if text.contains("portugues") {
            return has(["brazil", "brasil", "pt br", "ptbr", "pob", "(br)"]) ? "pt-br" : "pt"
        }
        if has(["spanish", "espanol", "castellano"]) || (matching && text.contains("español")) {
            return has(["latin", "lat am", "latam", "es 419", "es419", "(419)"]) || (matching && text.contains("la"))
                ? "es-419" : "es"
        }
        if matching {
            if text.contains("indonesia") { return "id" }
            if has(["bahasa malaysia", "bahasa melayu", "malaysian"]) { return "ms" }
            return raw == "spl" ? "es-419" : raw
        }
        let words = Set(text.components(separatedBy: " "))
        if let known = names.first(where: { words.contains($0.0) }) { return known.1 }
        let first = base(raw)
        let language = aliases[first] ?? first
        let suffix = raw.dropFirst(first.count + 1)
        return suffix.isEmpty || language.contains("-") ? language : language + "-" + suffix
    }

    static func label(_ value: String?) -> String {
        switch code(value) ?? "none" {
        case "none": "None"
        case "device": "Device language"
        case "default": "Default (media file)"
        case "original": "Original language"
        case "forced": "Forced"
        case let language: labels[language] ?? "Unknown"
        }
    }

    static func key(_ value: String?) -> String {
        guard let language = code(value), !["und", "unknown", "unk"].contains(language) else { return unknown }
        if language == "pt-br" || language == "es-419" { return language }
        let primary = base(language)
        return primary.isEmpty ? unknown : primary
    }

    static func sameAudio(_ value: String?, _ target: String) -> Bool {
        guard let a = code(value), let b = code(target) else { return false }
        return base(a) == base(b)
    }

    static func matches(_ value: String?, _ target: String) -> Bool {
        guard let value, let goal = code(target, matching: true) else { return false }
        func accepts(_ tag: String) -> Bool {
            guard let actual = code(tag, matching: true) else { return false }
            return actual == goal || (goal != "pt" && goal != "es" && actual.hasPrefix(goal + "-"))
        }
        if accepts(value) { return true }
        return value.split { "-_./ ".contains($0) }.dropFirst().contains { $0.count == 3 && accepts(String($0)) }
    }

    static func name(_ code: String) -> String {
        if ["und", "unk", "unknown"].contains(code) { return "unknown" }
        return labels[base(code)]?.components(separatedBy: " (").first?.lowercased() ?? code
    }

    static func mentions(_ target: String, in text: String) -> Bool {
        guard let lang = code(target, matching: true) else { return false }
        if text.contains(name(lang)) { return true }
        var start = text.startIndex
        while let range = text.range(of: lang, range: start..<text.endIndex) {
            let before = text[..<range.lowerBound].last
            let after = text[range.upperBound...].first
            if ![before, after].compactMap({ $0 }).contains(where: { $0.isLetter || $0.isNumber }) { return true }
            start = text.index(after: range.lowerBound)
        }
        return false
    }

    static func variant(_ language: String?, text: String, grouping: Bool = false) -> String {
        let lang = grouping ? key(language) : code(language, matching: true) ?? ""
        if lang == "ms" && !grouping && text.contains("indonesia") { return "id" }
        guard lang == "pt" || lang == "es" else { return lang }
        let flags = regionalTags(language: lang, text: text, grouping: grouping)
        return flags.american && !flags.european ? (lang == "pt" ? "pt-br" : "es-419") : lang
    }

    static func regionalTags(language: String, text: String, grouping: Bool = false) -> (american: Bool, european: Bool)
    {
        func has(_ terms: [String]) -> Bool { terms.contains { text.contains($0) } }
        if base(language) == "pt" {
            return (
                has(["pt-br", "pt_br", "pob", "brazil", "brasil", "(br)"]) || (!grouping && text.contains(" br")),
                has(["pt-pt", "pt_pt", "portugal", "european", "europeu", "iberian", "(eu)"])
                    || (!grouping && text.contains(" eu"))
            )
        }
        return (
            has(["es-419", "es_419", "es-la", "es-lat", "latino", "latam", "latin america"])
                || (!grouping && text.contains("lat am")),
            has(["es-es", "es_es", "castilian", "castellano", "spain", "españa", "espana", "iberian"])
        )
    }
}

struct LanguagePreferences {
    static let audioKey = "preferred_audio_language"
    static let secondAudioKey = "secondary_preferred_audio_language"
    static let subtitleKey = "preferred_subtitle_language"
    static let secondSubtitleKey = "secondary_preferred_subtitle_language"
    static let forcedKey = "subtitle_use_forced_subtitles"
    static let preferredOnlyKey = "subtitle_show_only_preferred_languages"
    let audio, subtitle: String
    let secondAudio, secondSubtitle: String?
    let useForced, preferredOnly: Bool
    let device: String

    init(_ defaults: UserDefaults? = nil, device: String = Locale.preferredLanguages.first ?? "") {
        func read(_ key: String) -> String? { Languages.code(defaults?.string(forKey: key)) }
        audio = read(Self.audioKey) ?? "device"
        subtitle = read(Self.subtitleKey) ?? "none"
        secondAudio = read(Self.secondAudioKey)
        secondSubtitle = read(Self.secondSubtitleKey)
        useForced = defaults?.object(forKey: Self.forcedKey) as? Bool ?? true
        preferredOnly = defaults?.bool(forKey: Self.preferredOnlyKey) == true
        self.device = device
    }

    func audioTargets(original: String?) -> [String] {
        let first = audio == "device" || (audio == "original" && original == nil) ? device : audio
        var result = [String]()
        for input in [first, secondAudio] {
            guard let value = Languages.code(input == "original" ? original : input),
                !["none", "forced", "default", "device"].contains(value), !result.contains(value)
            else { continue }
            result.append(value)
        }
        return result
    }

    var preferred: [String] {
        var result = [String]()
        for input in [subtitle == "device" ? device : subtitle, secondSubtitle] {
            guard let value = Languages.code(input), !["none", "default", "forced"].contains(value),
                !result.contains(value)
            else { continue }
            result.append(value)
        }
        return result
    }
    var automatic: [String] { subtitle == "none" || subtitle == "forced" ? [] : preferred }
}
