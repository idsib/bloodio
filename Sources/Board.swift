import AppKit

private final class Shelf: NSView {
    let grid = PosterGrid(frame: .zero)
    private let status = label("Loading…", 14, secondary: true)
    private let body: NSStackView

    init(_ title: String, compact: Bool, action: ActionButton? = nil) {
        var header: [NSView] = [heading(title, section: true), NSView()]
        if let action { header.append(action) }
        body = column([stack(header, horizontal: true), status, grid], gap: 10)
        super.init(frame: .zero)
        grid.horizontal = true
        grid.heightAnchor.constraint(equalToConstant: compact ? 214 : 258).isActive = true
        grid.isHidden = true
        grid.setAccessibilityLabel(title)
        fill(with: body)
    }

    required init?(coder: NSCoder) { nil }

    func show(_ items: [Media], empty: String = "No titles found") {
        status.stringValue = empty
        status.isHidden = !items.isEmpty
        grid.isHidden = items.isEmpty
        grid.display(Array(items.prefix(15)))
    }
}

@MainActor
final class Board: NSView {
    var open: ((Media, Addon?) -> Void)?
    var discover: ((Feed?) -> Void)?
    var search: (() -> Void)?
    var library: (() -> Void)?
    private var request: Task<Void, Never>?

    init(feeds: [Feed], profiles: Profiles, client: Client, compact: Bool, artwork: Bool) {
        super.init(frame: .zero)
        let find = ActionButton("Search", symbol: "search") { [weak self] in self?.search?() }
        let header = stack([heading("Home"), NSView(), find], horizontal: true)
        let more = ActionButton("Library", symbol: "arrow-right", style: Hero.current.ghost) { [weak self] in
            self?.library?()
        }
        let watching = Shelf("Continue Watching", compact: compact, action: more)
        let ongoing = profiles.project("continue")
        for item in ongoing { watching.grid.fractions[item.key] = item.fraction }
        watching.grid.open = { [weak self] item in self?.open?(item, nil) }
        watching.show(
            ongoing.map { $0.media(artwork: artwork) },
            empty: profiles.current.remember
                ? "Your in-progress movies and episodes will appear here." : "Watch history is off for this profile.")
        var rows: [NSView] = [watching]
        let picks = Shelf("Recommendations", compact: compact)
        picks.grid.open = { [weak self] item in self?.open?(item, nil) }
        if profiles.current.recommendations && !feeds.isEmpty { rows.append(picks) }

        var seen = Set<String>()
        var previews = feeds.filter { seen.insert($0.kind).inserted }.prefix(4).map { $0 }
        if profiles.current.recommendations,
            let featured = feeds.first(where: { $0.name == "Featured" && $0.kind == "Movie" }),
            !previews.contains(where: { $0.key == featured.key })
        {
            previews.append(featured)
        }
        let shelves = previews.map { feed in
            let all = ActionButton("See all", symbol: "chevron-right", style: Hero.current.ghost) { [weak self] in
                self?.discover?(feed)
            }
            all.setAccessibilityLabel("See all \(feed.kind) · \(feed.name)")
            let shelf = Shelf("\(feed.kind) · \(feed.name)", compact: compact, action: all)
            shelf.grid.open = { [weak self] item in self?.open?(item, feed.addon) }
            return shelf
        }
        rows += shelves
        if previews.isEmpty {
            rows.append(label("Install a catalog in Addons to browse recommendations.", secondary: true))
        }
        fill(with: column([header, scrolling(column(rows, gap: 26))], gap: 20))
        request = Task {
            await withTaskGroup(of: (Int, [Media]?, String).self) { group in
                for (i, feed) in previews.enumerated() {
                    group.addTask {
                        guard let url = feed.endpoint() else {
                            return (i, nil, ClientError.unsupported.localizedDescription)
                        }
                        do {
                            let page = try await client.catalog(at: url)
                            return (i, Array(page.items.prefix(24)), "")
                        } catch { return (i, nil, ClientError.message(error)) }
                    }
                }
                var pages = Array(repeating: [Media](), count: previews.count)
                for await (index, items, error) in group {
                    guard !Task.isCancelled else { return }
                    pages[index] = items ?? []
                    shelves[index].show(items ?? [], empty: items == nil ? error : "No titles found")
                }
                guard !Task.isCancelled, profiles.current.recommendations else { return }
                var candidates = [Media]()
                for i in 0..<24 {
                    for page in pages where page.indices.contains(i) { candidates.append(page[i]) }
                }
                let byKey = Dictionary(candidates.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
                let matches = profiles.project("picks", candidates: candidates).compactMap { byKey[$0.key] }
                picks.show(matches, empty: "No new suggestions. Try another catalog in Discover.")
            }
        }
    }

    required init?(coder: NSCoder) { nil }
    deinit { request?.cancel() }
}

@MainActor
final class LibraryPage: NSView, NSSearchFieldDelegate {
    private let profiles: Profiles
    private let artwork: Bool
    private let grid = PosterGrid(frame: .zero)
    private let state = label("", 14, secondary: true)
    private let search = NSSearchField()
    var open: ((Media) -> Void)? {
        didSet { grid.open = open }
    }

    init(profiles: Profiles, compact: Bool, artwork: Bool) {
        self.profiles = profiles
        self.artwork = artwork
        super.init(frame: .zero)
        grid.compact = compact
        search.delegate = self
        let header = stack(
            [heading("Library"), NSView(), searchBox(search, placeholder: "Find a saved or watched title")],
            horizontal: true)
        let orders = LibraryOrder.allCases
        let picker = Picker(
            "Library order", items: orders.map(\.title),
            selected: orders.firstIndex { $0.rawValue == profiles.current.order } ?? 0
        ) { [weak self] i in
            do {
                try profiles.edit { $0.order = orders[i].rawValue }
                self?.refresh()
            } catch {
                if let window = self?.window {
                    alert(window, title: "Couldn’t save order", detail: error.localizedDescription)
                }
            }
        }
        let options = stack([picker, NSView(), state], horizontal: true)
        fill(with: column([header, options, grid]))
        refresh()
    }

    required init?(coder: NSCoder) { nil }
    func controlTextDidChange(_ notification: Notification) { refresh() }

    func refresh() {
        let matches = profiles.project(profiles.current.order, query: search.stringValue)
        grid.fractions.removeAll()
        for item in matches where item.fraction > 0 { grid.fractions[item.key] = item.fraction }
        grid.display(matches.map { $0.media(artwork: artwork) })
        state.stringValue =
            profiles.records.isEmpty ? "Save a title from its details to start." : "\(matches.count) titles"
    }
}
