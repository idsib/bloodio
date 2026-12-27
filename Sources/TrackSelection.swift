import Foundation

struct MediaTrack: Codable, Equatable {
    let id, label: String
    let language: String?
    let forced: Bool
    let badge: String?

    init(id: String, label: String, language: String?, forced: Bool = false, badge: String? = nil) {
        self.id = id
        self.label = String(label.prefix(256))
        self.language = language.map { String($0.prefix(128)) }
        self.badge = badge
        let text = [label, language, id].compactMap { $0 }.joined(separator: " ").lowercased()
        self.forced = forced || text.contains("forced") || (text.contains("songs") && text.contains("sign"))
    }

    var text: String { [label, language, id].compactMap { $0 }.joined(separator: " ").lowercased() }
    var key: String { Languages.variant(language, text: text, grouping: true) }
    var variant: String { Languages.variant(language, text: text) }
    var menuTitle: String {
        ["Embedded", label, forced && !label.localizedCaseInsensitiveContains("forced") ? "Forced" : nil, badge]
            .compactMap { $0 }.joined(separator: " · ")
    }
    func matches(_ target: String) -> Bool {
        Languages.matches(language, target) || Languages.mentions(target, in: text)
    }
    var audioTarget: String? {
        if let language, !language.isEmpty, language.lowercased() != "und" { return language }
        return Languages.options.first { Languages.mentions($0.code, in: text) }?.code
    }

    func matchesSubtitle(_ language: String?, matches: (String) -> Bool) -> Bool {
        if let target = audioTarget, matches(target) { return true }
        guard let lang = Languages.code(language, matching: true), lang != "und" else { return false }
        return text.contains(Languages.name(lang))
    }

    static func preferredAudio(_ tracks: [Self], targets: [String], selected: Int?) -> Int? {
        for language in targets {
            let candidates = tracks.indices.filter { Languages.sameAudio(tracks[$0].language, language) }
            if let selected, candidates.contains(selected) { return selected }
            if let first = candidates.first { return first }
            if let match = tracks.firstIndex(where: { Languages.code($0.language) == nil && $0.matches(language) }) {
                return match
            }
        }
        return nil
    }

    func restoreAudio(in tracks: [Self]) -> Int? {
        let lang = Languages.code(language)
        let strict = tracks.indices.filter { lang == nil || Languages.code(tracks[$0].language) == lang }
        let name = label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        func contains(_ i: Int) -> Bool { name.isEmpty || tracks[i].label.lowercased().contains(name) }
        if !id.isEmpty,
            let found = strict.first(where: { tracks[$0].id.caseInsensitiveCompare(id) == .orderedSame && contains($0) }
            )
        {
            return found
        }
        if !name.isEmpty {
            if let exact = strict.first(where: { tracks[$0].label.lowercased() == name }) { return exact }
            if let similar = strict.first(where: contains) { return similar }
        }
        guard let lang else { return nil }
        let possible = tracks.indices.filter { Languages.sameAudio(tracks[$0].language, lang) }
        return possible.first { tracks[$0].variant == variant } ?? possible.first
    }

    func restoreSubtitle(in tracks: [Self]) -> Int? {
        let possible = tracks.indices.filter { !forced || tracks[$0].forced }
        if !id.isEmpty,
            let same = possible.first(where: { i in
                tracks[i].id == id
                    && (language == nil || tracks[i].language == nil
                        || Languages.matches(tracks[i].language, language ?? ""))
            })
        {
            return same
        }
        if let language, !language.isEmpty {
            let candidates = possible.filter { tracks[$0].matches(language) }
            if let first = candidates.first { return candidates.first { tracks[$0].variant == variant } ?? first }
        }
        return possible.first { !label.isEmpty && tracks[$0].label.caseInsensitiveCompare(label) == .orderedSame }
    }
}

enum CaptionChoice: Equatable {
    case off, file
    case embedded(Int)
    case addon(Subtitle)
}

struct SubtitlePlan {
    let targets: [String]
    let forcedOnly: Bool
    let audio: MediaTrack?
    let useForced: Bool

    init?(audio: MediaTrack?, preferredAudio: [String], languages: LanguagePreferences) {
        self.audio = audio
        useForced = languages.useForced
        guard !useForced || audio != nil else { return nil }
        let requested = languages.automatic.compactMap { Languages.code($0, matching: true) }
        var forced: String?
        if useForced, let audio {
            if let primary = requested.first {
                let base = Languages.base(primary)
                if audio.matches(primary) || (base != primary && [base, primary].contains(audio.variant)) {
                    forced = primary
                }
            } else if preferredAudio.contains(where: audio.matches) {
                forced = audio.audioTarget
            }
        }
        forcedOnly = forced != nil
        targets = forced.map { [$0] } ?? requested
    }

    private func embedded(_ tracks: [MediaTrack]) -> Int? {
        let candidates = tracks.indices.filter { tracks[$0].forced == forcedOnly }
        for (rank, target) in targets.enumerated() {
            let regional = target == "pt-br" || target == "es-419"
            if forcedOnly {
                guard let audio else { return nil }
                let sameAudio = candidates.filter {
                    audio.matchesSubtitle(tracks[$0].language, matches: tracks[$0].matches)
                }
                return sameAudio.first { tracks[$0].matches(target) }
                    ?? sameAudio.first { regional && tracks[$0].variant == target }
            }
            let direct = candidates.filter { tracks[$0].matches(target) }
            if direct.isEmpty && !regional { continue }
            if direct.count == 1, let i = direct.first {
                if ["pt", "es"].contains(target), tracks[i].variant != target,
                    tracks[i].variant != tracks[i].language?.lowercased()
                {
                    continue
                }
                return i
            }
            let base = Languages.base(target)
            if base != "pt" && base != "es" { return direct.first }
            let pool =
                direct.isEmpty
                ? candidates.filter { Languages.code(tracks[$0].language, matching: true) == base } : direct
            func tags(_ i: Int) -> (wanted: Bool, other: Bool) {
                let flags = Languages.regionalTags(language: base, text: tracks[i].text)
                return regional ? (flags.american, flags.european) : (flags.european, flags.american)
            }
            if let exact = pool.first(where: { tags($0).wanted && !tags($0).other }) { return exact }
            if let tagged = pool.first(where: { tags($0).wanted }) { return tagged }
            if !regional, let generic = pool.first(where: { !tags($0).other }) { return generic }
            if let first = direct.first { return first }
            if rank == 0 { return nil }
        }
        return nil
    }

    // Called after the initial media scan. A secondary choice waits for slower providers.
    func choose(tracks: [MediaTrack], addons: [Subtitle], loading: Bool, current: CaptionChoice) -> CaptionChoice {
        guard let first = targets.first else { return .off }
        if let i = embedded(tracks) {
            let rank = targets.firstIndex { Languages.matches(tracks[i].variant, $0) } ?? 0
            if rank > 0 {
                if loading { return current }
                if let better = addons.first(where: { Languages.matches($0.language, first) }) { return .addon(better) }
            }
            return .embedded(i)
        }
        if forcedOnly, let audio {
            if loading {
                if case .embedded(let i) = current, tracks.indices.contains(i), tracks[i].forced,
                    tracks[i].matches(first)
                {
                    return current
                }
                return .off
            }
            let match = addons.first {
                $0.forced && $0.matches(first) && audio.matchesSubtitle($0.language, matches: $0.matches)
            }
            return match.map(CaptionChoice.addon) ?? .off
        }
        if case .addon(let selected) = current, !useForced || !selected.forced,
            Languages.matches(selected.language, first)
        {
            return current
        }
        guard !loading else { return .off }
        for target in targets {
            if let match = addons.first(where: { (!useForced || !$0.forced) && Languages.matches($0.language, target) })
            {
                return .addon(match)
            }
        }
        return .off
    }
}

struct SubtitleGroup {
    let key: String
    let choices: [CaptionChoice]

    static func menu(tracks: [MediaTrack], addons: [Subtitle], languages: LanguagePreferences, current: CaptionChoice)
        -> [Self]
    {
        var groups = [String: [CaptionChoice]]()
        for (index, track) in tracks.enumerated() {
            groups[track.key, default: []].append(.embedded(index))
        }
        var seen = Set<String>()
        var items = addons
        if case .addon(let sub) = current, !items.contains(sub) { items.insert(sub, at: 0) }
        let targets = languages.preferred
        let filter = languages.preferredOnly && !targets.isEmpty
        for sub in items where seen.insert(sub.optionID).inserted {
            if filter, current != .addon(sub), sub.key != Languages.unknown,
                !targets.contains(where: { Languages.matches(sub.language, $0) })
            {
                continue
            }
            groups[sub.key, default: []].append(.addon(sub))
        }
        let preferred = targets.map { Languages.key($0) }
        let keys = groups.keys.filter { key in
            !filter || key == Languages.unknown || preferred.contains(key) || groups[key]?.contains(current) == true
        }.sorted { a, b in
            let rankA = preferred.firstIndex(of: a) ?? preferred.count
            let rankB = preferred.firstIndex(of: b) ?? preferred.count
            if rankA != rankB { return rankA < rankB }
            if a == Languages.unknown || b == Languages.unknown { return b == Languages.unknown && a != b }
            return a < b
        }
        return keys.map { Self(key: $0, choices: groups[$0] ?? []) }
    }
}
