import AVKit
import UniformTypeIdentifiers

extension AVMediaSelectionGroup {
    fileprivate var mediaTracks: [MediaTrack] {
        options.enumerated().map { index, option in
            let badge = option.mediaSubTypes.compactMap { subtype -> String? in
                var bytes = subtype.uint32Value.bigEndian
                let codec = withUnsafeBytes(of: &bytes) { String(decoding: $0, as: UTF8.self) }
                switch codec.lowercased().trimmingCharacters(in: .whitespaces) {
                case "ass", "ssa": return "ASS"
                case "pgs", "pgss": return "PGS"
                case "dvd", "vobs": return "VobSub"
                case "dvb", "dvbs": return "DVB"
                default: return nil
                }
            }.first
            return MediaTrack(
                id: String(index), label: option.displayName,
                language: option.extendedLanguageTag ?? option.locale?.language.languageCode?.identifier,
                forced: option.hasMediaCharacteristic(.containsOnlyForcedSubtitles), badge: badge)
        }
    }

    fileprivate func selected(in item: AVPlayerItem) -> Int? {
        item.currentMediaSelection.selectedMediaOption(in: self).flatMap { options.firstIndex(of: $0) }
    }
}

private final class PlayerSurface: AVPlayerView {
    var step: Int64 = 10
    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard let player, event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty else {
            return super.keyDown(with: event)
        }
        switch event.keyCode {
        case 123, 124: Playback.jump(player, seconds: event.keyCode == 123 ? -step : step)
        case 49:
            if event.isARepeat { return }
            if player.rate == 0 {
                if let item = player.currentItem, item.duration.isNumeric, player.currentTime() >= item.duration {
                    player.seek(to: .zero)
                }
                player.play()
            } else {
                player.pause()
            }
        default: super.keyDown(with: event)
        }
    }
}

@MainActor
final class PlayerWindow: NSObject, NSWindowDelegate {
    var onClose: (() -> Void)?
    var onProgress: ((Int, Int) -> Bool)? {
        didSet {
            if let progress {
                player.removeTimeObserver(progress)
                self.progress = nil
            }
            guard onProgress != nil else { return }
            progress = player.addPeriodicTimeObserver(
                forInterval: CMTime(seconds: 15, preferredTimescale: 1), queue: .main
            ) {
                [weak self] _ in MainActor.assumeIsolated { self?.savePosition() }
            }
        }
    }
    private var progress: Any?
    private let options: PlayerOptions
    private let context: PlaybackContext?
    private let memory: TrackMemory?
    private let inline: [Subtitle]
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 960, height: 594),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered, defer: false)
    private let surface = PlayerSurface()
    private let player: AVPlayer
    private let caption = NSTextField(wrappingLabelWithString: "")
    private let status = label("Loading…", 13, secondary: true)
    private let audio = NSPopUpButton(frame: .zero, pullsDown: false)
    private var audible: AVMediaSelectionGroup?
    private var legible: AVMediaSelectionGroup?
    private var tracks: Task<Void, Never>?
    private let choices = NSPopUpButton(frame: .zero, pullsDown: false)
    private var audioTracks = [MediaTrack]()
    private var selectedAudio: Int?
    private var embedded = [MediaTrack]()
    private var scanned = false
    private var selection = CaptionChoice.off
    private var menuOptions = [CaptionChoice?]()
    private var pending: CaptionChoice?
    private var explicit = false
    private var restore: SavedTracks.Selection?
    private var loading = false
    private var message: String?
    private var failedDownloads = Set<URL>()
    private var subtitles: [Subtitle] = []
    private var watch: NSKeyValueObservation?
    private var boundary: Any?
    private var track = Timeline(cues: [])
    private var discovery: Task<Void, Never>?
    private var download: Task<Void, Never>?
    private var stopped = false

    convenience init(
        url: URL, name: String, inline: [Subtitle] = [], options: PlayerOptions = PlayerOptions(),
        start: Int = 0, context: PlaybackContext? = nil, memory: TrackMemory? = nil
    )
        throws
    {
        try self.init(
            item: Playback.item(url, options: options), name: name, inline: inline, options: options, start: start,
            context: context, memory: memory)
    }

    init(
        item: AVPlayerItem, name: String, inline: [Subtitle] = [], options: PlayerOptions = PlayerOptions(),
        start: Int = 0, context: PlaybackContext? = nil, memory: TrackMemory? = nil
    ) {
        self.options = options
        self.context = context
        self.memory = memory
        restore = memory?.saved.subtitle
        self.inline = Subtitle.merge(inline, [])
        subtitles = self.inline
        player = AVPlayer(playerItem: item)
        player.appliesMediaSelectionCriteriaAutomatically = false
        super.init()
        window.isReleasedWhenClosed = false
        window.backgroundColor = .black
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.title = name
        window.minSize = NSSize(width: 520, height: 350)
        window.collectionBehavior = .fullScreenPrimary
        window.delegate = self
        status.textColor = .secondaryLabelColor
        surface.step = Int64(options.seek)
        surface.player = player
        surface.controlsStyle = .floating
        surface.showsFullScreenToggleButton = true
        surface.allowsPictureInPicturePlayback = true
        audio.target = self
        audio.action = #selector(selectAudio)
        audio.isHidden = true
        audio.setAccessibilityLabel("Audio track")
        audio.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
        choices.target = self
        choices.action = #selector(selectCaption)
        choices.setAccessibilityLabel("Subtitles")
        choices.widthAnchor.constraint(lessThanOrEqualToConstant: 290).isActive = true
        for control in [audio, choices] {
            control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        choices.autoenablesItems = false
        renderChoices()
        let bar = stack([brand(120), status, NSView(), audio, choices], horizontal: true)
        bar.edgeInsets = NSEdgeInsets(top: 10, left: 18, bottom: 10, right: 18)
        let column = stack([bar, surface], gap: 0)
        window.contentView?.fill(with: column)
        bar.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        surface.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        if let overlay = surface.contentOverlayView {
            caption.font = .systemFont(ofSize: CGFloat(options.caption), weight: .semibold)
            caption.textColor = .white
            caption.alignment = .center
            caption.backgroundColor = .black
            caption.drawsBackground = true
            caption.maximumNumberOfLines = 4
            caption.isHidden = true
            caption.translatesAutoresizingMaskIntoConstraints = false
            overlay.addSubview(caption)
            NSLayoutConstraint.activate([
                caption.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
                caption.bottomAnchor.constraint(equalTo: overlay.bottomAnchor, constant: -80),
                caption.widthAnchor.constraint(lessThanOrEqualTo: overlay.widthAnchor, multiplier: 0.88),
            ])
        }
        watch = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let state = item.status
            Task { @MainActor in
                guard let self, !self.stopped else { return }
                switch state {
                case .failed: self.failed()
                case .readyToPlay:
                    self.status.stringValue = ""
                    if start > 0 && self.tracks == nil {
                        if item.duration.isNumeric && Double(start) < item.duration.seconds {
                            self.player.seek(to: CMTime(seconds: Double(start), preferredTimescale: 600))
                        }
                        self.player.play()
                    }
                    self.loadTracks(item)
                default: break
                }
            }
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateCaption),
            name: .AVPlayerItemTimeJumped, object: item)
        NotificationCenter.default.addObserver(
            self, selector: #selector(failed),
            name: .AVPlayerItemFailedToPlayToEndTime, object: item)
        NotificationCenter.default.addObserver(
            self, selector: #selector(savePosition), name: .AVPlayerItemDidPlayToEndTime, object: item)
        NotificationCenter.default.addObserver(
            self, selector: #selector(syncTracks),
            name: AVPlayerItem.mediaSelectionDidChangeNotification, object: item)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(surface)
        if start == 0 { player.play() }
        if options.discoverSubtitles, let context, let url = (item.asset as? AVURLAsset)?.url, !url.isFileURL {
            loading = true
            renderChoices()
            discovery = Task { [weak self] in
                do {
                    let results = try await context.library.subtitles(
                        type: context.type, id: context.videoID,
                        hints: context.hints, source: url
                    ) { [weak self] rows in
                        guard let self, !self.stopped, !Task.isCancelled else { return }
                        self.subtitles = Subtitle.merge(self.inline, rows)
                        self.resolveCaptions()
                    }
                    guard let self, !Task.isCancelled else { return }
                    self.subtitles = Subtitle.merge(self.inline, results)
                    if self.subtitles.isEmpty { self.message = "No subtitles found" }
                } catch ClientError.unsupported {
                    // An installed catalog need not provide subtitles.
                } catch {
                    if !Task.isCancelled { self?.message = "Subtitle provider unavailable" }
                }
                guard let self, !self.stopped, !Task.isCancelled else { return }
                self.loading = false
                self.resolveCaptions()
            }
        }
    }

    func close() { window.close() }

    @objc private func savePosition() {
        guard let onProgress, let duration = player.currentItem?.duration.seconds,
            duration.isFinite, duration > 0, duration <= 31_536_000
        else { return }
        let time = player.currentTime().seconds
        guard time.isFinite, time >= 1, time <= duration + 1 else { return }
        if onProgress(Int(time), Int(duration)) { self.onProgress = nil }
    }

    func windowDidMiniaturize(_ notification: Notification) {
        if options.pauseWhenMinimized { player.pause() }
    }

    func windowWillClose(_ notification: Notification) {
        savePosition()
        onProgress = nil
        stopped = true
        discovery?.cancel()
        download?.cancel()
        tracks?.cancel()
        watch = nil
        NotificationCenter.default.removeObserver(self)
        setTrack([])
        player.pause()
        player.replaceCurrentItem(with: nil)
        surface.player = nil
        onClose?()
    }

    private func loadTracks(_ item: AVPlayerItem) {
        guard tracks == nil else { return }
        tracks = Task { [weak self] in
            let group = try? await item.asset.loadMediaSelectionGroup(for: .audible)
            let captions = try? await item.asset.loadMediaSelectionGroup(for: .legible)
            var available = group?.mediaTracks ?? []
            if available.isEmpty, let only = try? await item.asset.loadTracks(withMediaType: .audio).first {
                let tag = try? await only.load(.extendedLanguageTag)
                let language = try? await only.load(.languageCode)
                available = [MediaTrack(id: "0", label: "", language: tag ?? language)]
            }
            guard let self, !Task.isCancelled else { return }
            self.audible = group
            self.legible = captions
            self.audioTracks = available
            self.embedded = captions?.mediaTracks ?? []
            if let group, group.options.count > 1 {
                self.audio.removeAllItems()
                for track in group.options {
                    self.audio.menu?.addItem(withTitle: "Audio · \(track.displayName)", action: nil, keyEquivalent: "")
                }
                self.audio.isHidden = false
            }
            let current = group?.selected(in: item) ?? (available.count == 1 ? 0 : nil)
            let targets = self.options.languages.audioTargets(original: self.context?.original)
            self.selectedAudio =
                self.memory?.saved.audio?.restoreAudio(in: available)
                ?? MediaTrack.preferredAudio(available, targets: targets, selected: current) ?? current
            if let index = self.selectedAudio, let group, group.options.indices.contains(index) {
                if index != current { item.select(group.options[index], in: group) }
                if !self.audio.isHidden { self.audio.selectItem(at: index) }
            }
            if let captions, let index = captions.selected(in: item) {
                if self.explicit { item.select(nil, in: captions) } else { self.selection = .embedded(index) }
            }
            self.scanned = true
            self.resolveCaptions()
        }
    }

    @objc private func syncTracks() {
        guard scanned, !stopped, let item = player.currentItem else { return }
        var changed = false
        if let index = audible?.selected(in: item), index != selectedAudio, audioTracks.indices.contains(index) {
            selectedAudio = index
            if !audio.isHidden { audio.selectItem(at: index) }
            saveAudio(index)
            changed = true
        }
        if let index = legible?.selected(in: item), selection != .embedded(index) {
            select(.embedded(index), manual: true)
        } else if case .embedded = selection, legible?.selected(in: item) == nil {
            select(.off, manual: true)
        } else if changed {
            resolveCaptions()
        }
    }

    private func saveAudio(_ index: Int) {
        do { try memory?.remember(audio: audioTracks[index]) } catch {
            status.stringValue = "Couldn’t save audio choice"
        }
    }

    @objc private func selectAudio() {
        let index = audio.indexOfSelectedItem
        guard let audible, audible.options.indices.contains(index), audioTracks.indices.contains(index) else { return }
        selectedAudio = index
        player.currentItem?.select(audible.options[index], in: audible)
        saveAudio(index)
        resolveCaptions()
        window.makeFirstResponder(surface)
    }

    @objc private func failed() {
        guard !stopped, status.stringValue != "Playback failed" else { return }
        status.stringValue = "Playback failed"
        alert(
            window, title: "Unable to play this source",
            detail: "Check the connection or choose a compatible stream. Bloodio uses the formats supported by macOS.")
    }

    private func resolveCaptions() {
        guard !stopped else { return }
        guard scanned, !explicit else { return renderChoices() }
        let available = subtitles.filter { !failedDownloads.contains($0.url) }
        if let saved = restore {
            var restored: CaptionChoice?
            switch saved {
            case .off: restored = .off
            case .embedded(let track):
                restored = track.restoreSubtitle(in: embedded).map(CaptionChoice.embedded)
            case .addon(let choice):
                if let context, choice.belongs(to: context.itemID) {
                    if let sub = choice.restore(available, loading: loading) {
                        restored = .addon(sub)
                    } else if options.discoverSubtitles, let cached = memory?.cached(choice, context: context),
                        !failedDownloads.contains(cached.url)
                    {
                        restored = .addon(cached)
                    } else if loading {
                        return renderChoices()
                    }
                }
            }
            restore = nil
            if let restored {
                explicit = true
                return select(restored, manual: false)
            }
        }
        let audio = selectedAudio.flatMap { audioTracks.indices.contains($0) ? audioTracks[$0] : nil }
        let languages = options.languages
        let plan = SubtitlePlan(
            audio: audio, preferredAudio: languages.audioTargets(original: context?.original), languages: languages)
        let choice = plan?.choose(tracks: embedded, addons: available, loading: loading, current: selection) ?? .off
        select(choice, manual: false)
    }

    private func renderChoices() {
        guard let menu = choices.menu else { return }
        let shown = pending ?? selection
        menuOptions.removeAll(keepingCapacity: true)
        menu.removeAllItems()
        func add(_ title: String, _ option: CaptionChoice? = nil) {
            let item = menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
            item.isEnabled = option != nil
            menuOptions.append(option)
        }
        add("Subtitles off", .off)
        add(selection == .file ? "Change subtitle file…" : "Open subtitle file…", .file)
        for group in SubtitleGroup.menu(
            tracks: embedded, addons: subtitles, languages: options.languages, current: shown)
        {
            add("\(Languages.label(group.key)) · \(group.choices.count)")
            for entry in group.choices {
                switch entry {
                case .embedded(let i): add(embedded[i].menuTitle, entry)
                case .addon(let sub): add(sub.menuTitle, entry)
                default: continue
                }
            }
        }
        if pending != nil { add("Loading subtitle…") }
        if loading { add("Finding subtitles…") } else if let message { add(message) }
        choices.selectItem(at: menuOptions.firstIndex(of: shown) ?? 0)
    }

    @objc private func selectCaption() {
        let index = choices.indexOfSelectedItem
        guard menuOptions.indices.contains(index), let choice = menuOptions[index] else { return }
        window.makeFirstResponder(surface)
        if choice != .file { return select(choice, manual: true) }
        renderChoices()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["srt", "vtt", "ass", "ssa"].compactMap { UTType(filenameExtension: $0) }
        panel.beginSheetModal(for: window) { [weak self] response in
            if response == .OK, let url = panel.url { self?.loadSubtitle(url) }
        }
    }

    private func select(_ choice: CaptionChoice, manual: Bool, file: URL? = nil) {
        if manual {
            explicit = true
            restore = nil
        } else if pending == choice || (pending == nil && choice == selection) {
            return renderChoices()
        }
        download?.cancel()
        pending = nil
        let url: URL
        switch choice {
        case .embedded, .off: return apply(choice, manual: manual, cues: [])
        case .file:
            guard let file, file.isFileURL else { return }
            url = file
        case .addon(let sub):
            if case .addon(let active) = selection, active.url == sub.url {
                return apply(choice, manual: manual, cues: track.cues)
            }
            url = sub.url
        }
        pending = choice
        renderChoices()
        let client = context?.library.client ?? .shared
        download = Task { [weak self] in
            do {
                let cues = try await Playback.captions(at: url, client: client)
                guard let self, !Task.isCancelled, !self.stopped else { return }
                self.apply(choice, manual: manual, cues: cues)
            } catch {
                guard let self, !Task.isCancelled, !self.stopped else { return }
                self.pending = nil
                if manual {
                    self.renderChoices()
                    alert(self.window, title: "Unable to open subtitles", detail: ClientError.message(error))
                } else {
                    self.explicit = false
                    self.failedDownloads.insert(url)
                    self.message = "Couldn’t load a matching subtitle"
                    if self.failedDownloads.count < 3 {
                        self.resolveCaptions()
                    } else {
                        self.select(.off, manual: false)
                    }
                }
            }
        }
    }

    private func apply(_ choice: CaptionChoice, manual: Bool, cues: [Cue]) {
        pending = nil
        selection = choice
        if let legible, let item = player.currentItem {
            if case .embedded(let i) = choice, legible.options.indices.contains(i) {
                if legible.selected(in: item) != i { item.select(legible.options[i], in: legible) }
            } else if manual || legible.selected(in: item) != nil {
                item.select(nil, in: legible)
            }
        }
        setTrack(cues)
        if !cues.isEmpty { message = nil }
        renderChoices()
        if manual {
            do { try memory?.remember(choice, tracks: embedded, itemID: context?.itemID ?? "") } catch {
                status.stringValue = "Couldn’t save subtitle choice"
            }
        }
    }

    func loadSubtitle(_ url: URL) {
        guard !stopped, url.isFileURL else { return }
        select(.file, manual: true, file: url)
    }

    private func setTrack(_ cues: [Cue]) {
        if let boundary { player.removeTimeObserver(boundary) }
        boundary = nil
        track = Timeline(cues: cues)
        if !cues.isEmpty {
            boundary = player.addBoundaryTimeObserver(forTimes: track.boundaries, queue: .main) { [weak self] in
                Task { @MainActor in self?.updateCaption() }
            }
        }
        updateCaption()
    }

    @objc private func updateCaption() {
        let time = player.currentTime()
        let text = time.isNumeric ? track.text(at: Int(time.convertScale(1000, method: .default).value)) : nil
        caption.isHidden = text == nil
        caption.stringValue = text ?? ""
    }
}
