import AppKit

@MainActor
final class Detail: NSView {
    let item: Media
    let library: Library
    var back: (() -> Void)?
    var manage: (() -> Void)?
    var play: ((URL, String, [Subtitle], (() async throws -> [Subtitle])?) -> Void)?
    private let poster = Poster(frame: .zero)
    private let title = label("", 32, weight: .bold)
    private let info = label("", 14, secondary: true)
    private let synopsis = NSTextField(wrappingLabelWithString: "")
    private let actions = stack([])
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
        synopsis.font = .systemFont(ofSize: 15)
        synopsis.textColor = .labelColor
        synopsis.maximumNumberOfLines = 6
        synopsis.lineBreakMode = .byWordWrapping
        synopsis.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let text = stack([title, info, synopsis, actions, sources], gap: 16)
        text.setCustomSpacing(7, after: title)
        let body = stack([poster, text], horizontal: true, gap: 32)
        body.alignment = .top
        let page = stack([nav, body, NSView()], gap: 32)
        fill(with: page)
        NSLayoutConstraint.activate([
            nav.widthAnchor.constraint(equalTo: page.widthAnchor),
            body.widthAnchor.constraint(equalTo: page.widthAnchor),
            poster.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.26),
            poster.heightAnchor.constraint(equalTo: poster.widthAnchor, multiplier: 1.5),
            text.trailingAnchor.constraint(equalTo: body.trailingAnchor),
            title.widthAnchor.constraint(equalTo: text.widthAnchor),
            info.widthAnchor.constraint(equalTo: text.widthAnchor),
            synopsis.widthAnchor.constraint(equalTo: text.widthAnchor),
            sources.widthAnchor.constraint(equalTo: text.widthAnchor),
        ])
        describe(item)
        sources.addArrangedSubview(label("Looking up details…", secondary: true))
    }

    required init?(coder: NSCoder) { nil }
    deinit { request?.cancel() }

    private func describe(_ media: Media) {
        title.stringValue = media.name
        title.toolTip = media.name
        info.stringValue = media.caption
        info.isHidden = media.caption.isEmpty
        synopsis.stringValue = media.description ?? ""
        synopsis.isHidden = synopsis.stringValue.isEmpty
        poster.show(media.poster ?? item.poster)
    }

    func load(provider: Addon?) {
        request = Task { [weak self, item, library] in
            let detail = try? await library.details(item, provider: provider)
            guard let self, !Task.isCancelled else { return }
            let media = detail ?? item
            self.describe(media)
            let videos = (media.videos ?? []).compactMap(\.value)
            let defaultID = media.behaviorHints?.defaultVideoId ?? media.id
            guard !videos.isEmpty, media.type != "tv" else {
                self.loadStreams(media.type == "tv" ? media.id : defaultID, inline: [])
                return
            }
            let initial = videos.firstIndex { $0.id == defaultID } ?? videos.firstIndex { $0.season == 1 } ?? 0
            let select: (Int) -> Void = { [weak self] index in
                let video = videos[index]
                self?.loadStreams(video.id, inline: (video.streams ?? []).compactMap(\.value))
            }
            if videos.count > 1 {
                self.actions.addArrangedSubview(
                    Picker("Episode", items: videos.map(\.label), selected: initial, choose: select))
            }
            select(initial)
        }
    }

    private func loadStreams(_ id: String, inline: [Stream]) {
        request?.cancel()
        for view in sources.arrangedSubviews { view.removeFromSuperview() }
        sources.addArrangedSubview(label("Finding streams…", secondary: true))
        request = Task { [weak self, library, item] in
            var listings = inline
            var message = "No streams found. Try another title or install a provider."
            do {
                listings += try await library.streams(type: item.type, id: id)
            } catch ClientError.unsupported {
                message = "Install a stream addon for this title."
            } catch { message = ClientError.message(error) }
            guard let self, !Task.isCancelled else { return }
            for view in self.sources.arrangedSubviews { view.removeFromSuperview() }
            let supported = listings.filter { $0.direct != nil || $0.external != nil }
            guard let first = supported.first else {
                if !listings.isEmpty { message = "No compatible HTTPS streams. Try another provider." }
                self.sources.addArrangedSubview(label(message, 14, secondary: true))
                self.sources.addArrangedSubview(ActionButton("Manage addons…") { [weak self] in self?.manage?() })
                return
            }
            self.chosen = first
            let button = ActionButton(first.direct == nil ? "Open in browser" : "Play", primary: true) { [weak self] in
                self?.open(id)
            }
            let menu = Picker("Stream", items: supported.map(\.label)) { [weak self, weak button] index in
                self?.chosen = supported[index]
                button?.title = supported[index].direct == nil ? "Open in browser" : "Play"
            }
            self.sources.addArrangedSubview(menu)
            self.sources.addArrangedSubview(button)
            if supported.count < listings.count {
                self.sources.addArrangedSubview(
                    label("Some sources require an unsupported transport.", 12, secondary: true))
            }
        }
    }

    private func open(_ id: String) {
        guard let chosen else { return }
        if let source = chosen.direct {
            let inline = (chosen.subtitles ?? []).compactMap(\.value)
            play?(
                source, item.name, inline,
                { [library, item] in
                    try await library.subtitles(type: item.type, id: id, hints: chosen.subtitleHints)
                })
        } else if let url = chosen.external, let window {
            let prompt = NSAlert()
            prompt.messageText = "Open \(url.host ?? "provider") in your browser?"
            prompt.addButton(withTitle: "Open")
            prompt.addButton(withTitle: "Cancel")
            prompt.beginSheetModal(for: window) { answer in
                if answer == .alertFirstButtonReturn { NSWorkspace.shared.open(url) }
            }
        }
    }
}
