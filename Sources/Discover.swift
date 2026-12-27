import AppKit

struct Feed {
    let addon: Addon
    let catalog: Catalog
    let kind: String
    let name: String
    let key: [String]
    var anime: Bool { kind == "Anime" && catalog.type == "series" }
    var years: [String] {
        catalog.genres.first?.count == 4 && catalog.genres.first.flatMap(Int.init) != nil ? catalog.genres : []
    }
    var localFilter: Bool { anime || !years.isEmpty }
    var genres: [String] {
        var choices = catalog.genres
        if localFilter {
            choices = addon.catalogs.first { $0.type == catalog.type && $0.id == "top" }?.genres ?? []
        }
        if kind == "Movie", addon.url.absoluteString == Addon.cinemeta, !choices.contains("Cinema") {
            choices.insert("Cinema", at: min(5, choices.count))
        }
        return choices
    }

    static func all(_ providers: [(String, Addon)]) -> [Feed] {
        var feeds = [Feed]()
        for (key, addon) in providers {
            for catalog in addon.catalogs where catalog.browsable {
                let kind = catalog.type.capitalized
                let name = catalog.name ?? catalog.id
                let identity = [key, catalog.type, catalog.id]
                feeds.append(Feed(addon: addon, catalog: catalog, kind: kind, name: name, key: identity))
                if addon.url.absoluteString == Addon.cinemeta, catalog.type == "series",
                    ["top", "imdbRating"].contains(catalog.id)
                {
                    for title in catalog.id == "top" ? ["Popular", "New"] : ["Featured"] {
                        feeds.append(
                            Feed(addon: addon, catalog: catalog, kind: "Anime", name: title, key: identity + [title]))
                    }
                }
            }
        }
        return feeds
    }

    func endpoint(genre: String = "", year: String = "", skip: Int = 0) -> URL? {
        var extras = [String: String]()
        if anime {
            extras["genre"] = "Anime"
        } else if !years.isEmpty {
            extras["genre"] = year.isEmpty ? years[0] : year
        } else if genre != "Cinema", !genre.isEmpty {
            extras["genre"] = genre
        } else if catalog.genreRequired, let first = catalog.genres.first {
            extras["genre"] = first
        }
        if skip > 0 { extras["skip"] = String(skip) }
        return addon.endpoint("catalog", catalog.type, catalog.id, extras: extras)
    }

    func filter(_ page: [Media], genre: String, now: Date = Date()) -> [Media] {
        var items = page
        if genre == "Cinema" && addon.url.absoluteString == Addon.cinemeta {
            let today = Int64(now.timeIntervalSince1970)
            items = items.filter { ($0.premiere.map { (today - 120 * 86400...today).contains($0) }) == true }
        } else if localFilter && !genre.isEmpty {
            items = items.filter { $0.genres?.contains(genre) == true }
        }
        if anime && name == "New" { items.sort { ($0.premiere ?? 0) > ($1.premiere ?? 0) } }
        return items
    }
}

@MainActor
final class Discover: NSView {
    private let feeds: [Feed]
    private let library: Library
    private let defaults: UserDefaults
    private let search = NSSearchField()
    private let state = label("", 13, secondary: true)
    private let grid = PosterGrid(frame: .zero)
    private let filters = stack([], horizontal: true, gap: 8)
    private let kinds = stack([], horizontal: true, gap: 4)
    private var feed: Feed?
    private var year = ""
    private var genre = ""
    private var query = ""
    private var searchKind = "All"
    private var titles = [Media]()
    private var nextSkip: Int?
    private var request: Task<Void, Never>?
    private lazy var more = ActionButton("Load more") { [weak self] in self?.load(reset: false) }
    var open: ((Media, Addon?) -> Void)?

    init(library: Library, feeds: [Feed], selected: Feed?, defaults: UserDefaults) {
        self.library = library
        self.feeds = feeds
        self.defaults = defaults
        super.init(frame: .zero)
        grid.compact = defaults.bool(forKey: "compactPosters")
        grid.open = { [weak self] item in
            guard let self else { return }
            self.open?(item, self.query.isEmpty ? self.feed?.addon : nil)
        }
        let field = searchBox(search, placeholder: "Search movies, series and anime")
        search.target = self
        search.action = #selector(submit)
        let header = stack([heading("Discover"), NSView(), field], horizontal: true)
        let refresh = ActionButton("Refresh", symbol: "refresh-cw", style: Hero.current.ghost) { [weak self] in
            self?.load(reset: true)
        }
        let status = stack([state, NSView(), refresh, more], horizontal: true, gap: 8)
        let page = column([header, kinds, filters, status, grid], gap: 12)
        fill(with: page)
        let saved = defaults.stringArray(forKey: "discoverFeed")
        let initial = selected ?? feeds.first { $0.key == saved } ?? feeds.first
        choose(initial, restore: initial?.key == saved)
    }

    required init?(coder: NSCoder) { nil }
    deinit { request?.cancel() }

    func focus() {
        window?.makeFirstResponder(search)
        search.selectText(nil)
    }

    private func choose(_ next: Feed?, restore: Bool = false) {
        feed = next
        query = ""
        search.stringValue = ""
        year = ""
        genre = ""
        if let next {
            let previous = restore ? defaults.string(forKey: "discoverGenre") ?? "" : ""
            if next.genres.contains(previous) { genre = previous }
            if next.catalog.genreRequired && !next.localFilter && genre.isEmpty { genre = next.genres.first ?? "" }
            let saved = restore ? defaults.string(forKey: "discoverYear") ?? "" : ""
            year = next.years.contains(saved) ? saved : next.years.first ?? ""
            defaults.set(next.key, forKey: "discoverFeed")
        }
        controls()
        load(reset: true)
    }

    @objc private func submit() {
        query = search.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        searchKind = "All"
        controls()
        load(reset: true)
    }

    private func controls() {
        for group in [kinds, filters] {
            for view in group.arrangedSubviews { view.removeFromSuperview() }
        }
        var types = [String]()
        for kind in feeds.map(\.kind) where !types.contains(kind) { types.append(kind) }
        if !query.isEmpty { types = ["All", "Movie", "Series", "Anime"] }
        let selected = query.isEmpty ? feed?.kind : searchKind
        let select: (String) -> Void = { [weak self] kind in
            guard let self else { return }
            if self.query.isEmpty {
                self.choose(self.feeds.first { $0.kind == kind })
            } else {
                self.searchKind = kind
                self.controls()
                self.display()
            }
        }
        if types.count > 4 || types.contains(where: { $0.count > 10 }) {
            kinds.addArrangedSubview(
                Picker("Type", items: types, selected: types.firstIndex(of: selected ?? "") ?? 0) {
                    select(types[$0])
                })
        } else {
            for kind in types {
                let button = ActionButton(kind, style: selected == kind ? Hero.current.selected : Hero.current.tab) {
                    select(kind)
                }
                button.setAccessibilitySelected(selected == kind)
                kinds.addArrangedSubview(button)
            }
        }
        if !query.isEmpty {
            filters.addArrangedSubview(label("Search results", 16, weight: .semibold))
            filters.addArrangedSubview(
                ActionButton("Clear") { [weak self] in
                    self?.search.stringValue = ""
                    self?.submit()
                })
        } else if let feed {
            let choices = feeds.filter { $0.kind == feed.kind }
            let multiple = Set(choices.map { $0.addon.url }).count > 1
            let names = choices.map { multiple ? "\($0.name) · \($0.addon.name)" : $0.name }
            let index = choices.firstIndex { $0.key == feed.key } ?? 0
            filters.addArrangedSubview(
                Picker("Catalog", items: names, selected: index) { [weak self] i in
                    self?.choose(choices[i])
                })
            if !feed.years.isEmpty {
                let years = feed.years
                filters.addArrangedSubview(
                    Picker("Year", items: years, selected: years.firstIndex(of: year) ?? 0) { [weak self] i in
                        self?.year = years[i]
                        self?.load(reset: true)
                    })
            }
            if !feed.genres.isEmpty {
                let values = (feed.catalog.genreRequired && !feed.localFilter ? [] : [""]) + feed.genres
                let names = values.map { $0.isEmpty ? "All genres" : $0 }
                let filter = Picker("Filter", items: names, selected: values.firstIndex(of: genre) ?? 0) {
                    [weak self] i in
                    self?.genre = values[i]
                    self?.load(reset: true)
                }
                if let i = values.firstIndex(of: "Cinema"), feed.addon.url.absoluteString == Addon.cinemeta {
                    filter.item(at: i)?.toolTip = "Movie premieres in the past 120 days"
                }
                filters.addArrangedSubview(filter)
            }
            filters.addArrangedSubview(NSView())
            filters.addArrangedSubview(label(feed.addon.name, 13, secondary: true))
        }
        kinds.isHidden = kinds.arrangedSubviews.isEmpty
        filters.isHidden = filters.arrangedSubviews.isEmpty
        more.isHidden = !query.isEmpty || feed?.catalog.paged != true
    }

    private func display(reset: Bool = true) {
        var visible = titles
        if query.isEmpty, let feed {
            visible = feed.filter(titles, genre: genre)
        } else if searchKind != "All" {
            visible = titles.filter { searchKind == "Anime" ? $0.anime == true : $0.type.capitalized == searchKind }
        }
        more.isEnabled = nextSkip != nil
        let count = visible.isEmpty ? "No titles found" : "\(visible.count) titles"
        let note = genre == "Cinema" && query.isEmpty ? " · Last 120 days" : ""
        state.stringValue = count + note
        grid.display(visible, reset: reset || (feed?.anime == true && feed?.name == "New"))
    }

    private func load(reset: Bool) {
        guard reset || nextSkip != nil else { return }
        request?.cancel()
        more.isEnabled = false
        if reset {
            nextSkip = nil
            titles.removeAll()
            grid.display([])
        }
        let text = query
        let skip = nextSkip ?? 0
        var endpoint: URL?
        if text.isEmpty {
            guard let feed else {
                state.stringValue = "Search or install a catalog addon."
                return
            }
            defaults.set(genre, forKey: "discoverGenre")
            defaults.set(year, forKey: "discoverYear")
            endpoint = feed.endpoint(genre: genre, year: year, skip: skip)
            guard endpoint != nil else {
                state.stringValue = "Unsupported catalog filter"
                return
            }
        }
        state.stringValue = "Loading…"
        request = Task { [weak self, library, endpoint] in
            do {
                let page: [Media]
                var next: Int?
                if let endpoint {
                    let result = try await library.client.catalog(at: endpoint, skip: skip)
                    page = result.items
                    next = result.nextSkip
                } else {
                    page = try await library.search(text)
                }
                guard let self, !Task.isCancelled else { return }
                var seen = Set(self.titles.map(\.key))
                let fresh = page.filter { seen.insert($0.key).inserted }
                self.titles += fresh.prefix(2000 - self.titles.count)
                self.nextSkip = !fresh.isEmpty && self.titles.count < 2000 ? next : nil
                self.display(reset: reset)
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.state.stringValue = ClientError.message(error)
                self.more.isEnabled = self.nextSkip != nil
            }
        }
    }
}
