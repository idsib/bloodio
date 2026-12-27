import AppKit

@MainActor
final class Detail: NSView {
    let item: Media
    let library: Library
    var back: (() -> Void)?
    var manage: (() -> Void)?
    var play: ((URL, String, [Subtitle], (() async throws -> [Subtitle])?) -> Void)?
    private let poster = Poster(frame: .zero)
    private let title = NSTextField(wrappingLabelWithString: "")
    private let info = NSTextField(wrappingLabelWithString: "")
    private let synopsis = NSTextField(wrappingLabelWithString: "")
    private let credits = NSTextField(wrappingLabelWithString: "")
    private let trailer = stack([])
    private let notice = stack([], horizontal: true)
    private let actions = stack([], horizontal: true)
    private let episode = NSTextField(wrappingLabelWithString: "")
    private let sources = stack([])
    private var request: Task<Void, Never>?
    private var chosen: Stream?

    init(item: Media, library: Library) {
        self.item = item
        self.library = library
        super.init(frame: .zero)
        let nav = stack(
            [
                brand(150),
                ActionButton("Back", symbol: "chevron.left") { [weak self] in self?.back?() },
                NSView(),
                ActionButton("Addons", symbol: "puzzlepiece.extension") { [weak self] in self?.manage?() },
            ], horizontal: true)
        title.font = .systemFont(ofSize: 32, weight: .bold)
        info.font = .systemFont(ofSize: 14, weight: .medium)
        info.textColor = .secondaryLabelColor
        synopsis.font = .systemFont(ofSize: 15)
        credits.font = .systemFont(ofSize: 13)
        credits.textColor = .secondaryLabelColor
        episode.font = .systemFont(ofSize: 14)
        episode.textColor = .secondaryLabelColor
        let text = stack([title, info, synopsis, credits, trailer, notice, actions, episode, sources], gap: 16)
        for field in [title, info, synopsis, credits, episode] {
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            field.widthAnchor.constraint(equalTo: text.widthAnchor).isActive = true
        }
        for row in [notice, actions, sources] {
            row.widthAnchor.constraint(lessThanOrEqualTo: text.widthAnchor).isActive = true
        }
        credits.isHidden = true
        trailer.isHidden = true
        notice.isHidden = true
        actions.isHidden = true
        episode.isHidden = true
        text.setCustomSpacing(7, after: title)
        let body = stack([poster, text], horizontal: true, gap: 32)
        body.alignment = .top
        let scroll = scrolling(body)
        let page = stack([nav, scroll], gap: 28)
        fill(with: page)
        let size = poster.widthAnchor.constraint(equalTo: body.widthAnchor, multiplier: 0.26)
        size.priority = .defaultHigh
        NSLayoutConstraint.activate([
            nav.widthAnchor.constraint(equalTo: page.widthAnchor),
            scroll.widthAnchor.constraint(equalTo: page.widthAnchor),
            size, poster.widthAnchor.constraint(lessThanOrEqualToConstant: 320),
            poster.heightAnchor.constraint(equalTo: poster.widthAnchor, multiplier: 1.5),
            text.trailingAnchor.constraint(equalTo: body.trailingAnchor),
        ])
        describe(item)
    }

    required init?(coder: NSCoder) { nil }
    deinit { request?.cancel() }

    private func describe(_ media: Media) {
        title.stringValue = media.name
        title.toolTip = media.name
        info.stringValue = media.caption
        info.isHidden = media.caption.isEmpty
        synopsis.stringValue = media.description ?? item.description ?? ""
        synopsis.isHidden = synopsis.stringValue.isEmpty
        poster.show(media.poster ?? item.poster)
    }

    private func showCredits(_ details: Details) {
        var lines = [String]()
        if !details.directors.isEmpty { lines.append("Directed by  " + details.directors.joined(separator: ", ")) }
        if !details.cast.isEmpty { lines.append("Cast  " + details.cast.joined(separator: ", ")) }
        credits.stringValue = lines.joined(separator: "\n")
        credits.isHidden = lines.isEmpty
        if let source = details.trailers.first(where: { $0.direct != nil || $0.external != nil }) {
            trailer.isHidden = false
            let button = ActionButton("Trailer", symbol: source.direct == nil ? "arrow.up.right" : "play") {
                [weak self] in
                if let url = source.direct {
                    self?.play?(url, "Trailer", (source.subtitles ?? []).compactMap(\.value), nil)
                } else if let url = source.external {
                    self?.openExternal(url)
                }
            }
            if source.direct == nil { button.identifier = NSUserInterfaceItemIdentifier("ExternalTrailer") }
            trailer.addArrangedSubview(button)
        }
    }

    func load(provider: Addon?) {
        request?.cancel()
        for row in [trailer, notice, actions, sources] {
            for view in row.arrangedSubviews { view.removeFromSuperview() }
        }
        credits.isHidden = true
        trailer.isHidden = true
        notice.isHidden = true
        actions.isHidden = true
        episode.isHidden = true
        sources.addArrangedSubview(label("Looking up details…", secondary: true))
        request = Task { [weak self, item, library] in
            let details = try? await library.details(item, provider: provider)
            let media = details?.item ?? item
            var selection: VideoSelection?
            var failed = details == nil
            guard !Task.isCancelled else { return }
            do { selection = try await library.selection(media, fallback: item) } catch { failed = true }
            guard let self, !Task.isCancelled else { return }
            self.describe(media)
            if let details { self.showCredits(details) }
            if failed {
                self.notice.isHidden = false
                self.notice.addArrangedSubview(label("Some details are unavailable.", 13, secondary: true))
                self.notice.addArrangedSubview(
                    ActionButton("Retry details") { [weak self] in self?.load(provider: provider) })
            }
            guard let selection else {
                let id = media.behaviorHints?.defaultVideoId ?? item.behaviorHints?.defaultVideoId ?? ""
                self.loadStreams(id.isEmpty ? media.id : id, inline: [])
                return
            }
            self.selectSeason(selection.seasons, at: selection.season, startingAt: selection.episode)
        }
    }

    private func selectSeason(_ seasons: [Season], at index: Int, startingAt initial: Int = 0) {
        for view in actions.arrangedSubviews { view.removeFromSuperview() }
        let season = seasons[index]
        if seasons.count > 1 || season.number != nil {
            let picker = Picker("Season", items: seasons.map(\.title), selected: index) { [weak self] choice in
                self?.selectSeason(seasons, at: choice)
            }
            picker.setContentCompressionResistancePriority(.required, for: .horizontal)
            actions.addArrangedSubview(picker)
        }
        if season.episodes.count > 1 || season.number != nil {
            let picker = Picker("Episode", items: season.episodes.map(\.label), selected: initial) {
                [weak self] choice in
                self?.selectVideo(season.episodes[choice])
            }
            actions.addArrangedSubview(picker)
        }
        actions.isHidden = actions.arrangedSubviews.isEmpty
        selectVideo(season.episodes[initial])
    }

    private func selectVideo(_ video: Video) {
        let date = video.released.map { Date(timeIntervalSince1970: Double($0)) }
        let released = date.map {
            ($0 > Date() ? "Upcoming · " : "") + $0.formatted(date: .abbreviated, time: .omitted)
        }
        episode.stringValue = [released, video.overview].compactMap { $0 }.filter { !$0.isEmpty }.joined(
            separator: "  ·  ")
        episode.isHidden = episode.stringValue.isEmpty
        let name = video.season.map { "\(item.name) · S\($0) · \(video.label)" } ?? item.name
        loadStreams(video.id, inline: video.streams, name: name)
    }

    private func loadStreams(_ id: String, inline: [Stream], name: String? = nil) {
        request?.cancel()
        chosen = nil
        for view in sources.arrangedSubviews { view.removeFromSuperview() }
        sources.addArrangedSubview(label("Finding streams…", secondary: true))
        request = Task { [weak self, library, item] in
            var listings = inline
            var message = "No streams found. Try another title or install a provider."
            var retry = false
            do {
                listings += try await library.streams(type: item.type, id: id)
            } catch ClientError.unsupported {
                message = "Install a stream addon for this title."
            } catch {
                message = ClientError.message(error)
                retry = true
            }
            guard let self, !Task.isCancelled else { return }
            for view in self.sources.arrangedSubviews { view.removeFromSuperview() }
            let supported = listings.filter { $0.direct != nil || $0.external != nil }
            guard let first = supported.first else {
                if !listings.isEmpty { message = "\(listings.count) sources require unsupported transports." }
                self.sources.addArrangedSubview(label(message, 14, secondary: true))
                if retry {
                    self.sources.addArrangedSubview(
                        ActionButton("Retry streams") { [weak self] in
                            self?.loadStreams(id, inline: inline, name: name)
                        })
                }
                self.sources.addArrangedSubview(ActionButton("Manage addons…") { [weak self] in self?.manage?() })
                return
            }
            self.chosen = first
            let button = ActionButton(first.direct == nil ? "Open in browser" : "Play", primary: true) { [weak self] in
                self?.open(id, name: name ?? item.name)
            }
            let menu = Picker("Stream", items: supported.map(\.label)) { [weak self, weak button] index in
                self?.chosen = supported[index]
                button?.title = supported[index].direct == nil ? "Open in browser" : "Play"
            }
            let count = supported.count == 1 ? "1 source" : "\(supported.count) sources"
            self.sources.addArrangedSubview(label(count, 13, weight: .medium, secondary: true))
            let row = stack([menu, button], horizontal: true)
            self.sources.addArrangedSubview(row)
            row.widthAnchor.constraint(lessThanOrEqualTo: self.sources.widthAnchor).isActive = true
            if supported.count < listings.count {
                self.sources.addArrangedSubview(
                    label("Some sources require an unsupported transport.", 12, secondary: true))
            }
        }
    }

    private func open(_ id: String, name: String) {
        guard let chosen else { return }
        if let source = chosen.direct {
            let inline = (chosen.subtitles ?? []).compactMap(\.value)
            play?(
                source, name, inline,
                { [library, item] in
                    try await library.subtitles(type: item.type, id: id, hints: chosen.subtitleHints)
                })
        } else if let url = chosen.external {
            openExternal(url)
        }
    }

    private func openExternal(_ url: URL) {
        guard let window else { return }
        let prompt = NSAlert()
        prompt.messageText = "Open \(url.host ?? "provider") in your browser?"
        prompt.addButton(withTitle: "Open")
        prompt.addButton(withTitle: "Cancel")
        prompt.beginSheetModal(for: window) { answer in
            if answer == .alertFirstButtonReturn { NSWorkspace.shared.open(url) }
        }
    }
}
