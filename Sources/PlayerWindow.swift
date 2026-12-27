import AVKit
import UniformTypeIdentifiers

private final class PlayerSurface: AVPlayerView {
    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard let player, event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty else {
            return super.keyDown(with: event)
        }
        switch event.keyCode {
        case 123, 124: Playback.jump(player, seconds: event.keyCode == 123 ? -10 : 10)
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
    private var subtitles: [Subtitle] = []
    private var watch: NSKeyValueObservation?
    private var boundary: Any?
    private var track = Timeline(cues: [])
    private var discovery: Task<Void, Never>?
    private var download: Task<Void, Never>?
    private var stopped = false

    convenience init(url: URL, name: String, inline: [Subtitle] = [], discover: (() async throws -> [Subtitle])? = nil)
        throws
    {
        try self.init(item: Playback.item(url), name: name, inline: inline, discover: discover)
    }

    init(item: AVPlayerItem, name: String, inline: [Subtitle] = [], discover: (() async throws -> [Subtitle])? = nil) {
        player = AVPlayer(playerItem: item)
        super.init()
        window.isReleasedWhenClosed = false
        window.backgroundColor = .black
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.title = name
        window.minSize = NSSize(width: 520, height: 350)
        window.collectionBehavior = .fullScreenPrimary
        window.delegate = self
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
        add(inline)
        let bar = stack([brand(120), status, NSView(), audio, choices], horizontal: true)
        bar.edgeInsets = NSEdgeInsets(top: 10, left: 18, bottom: 10, right: 18)
        let column = stack([bar, surface], gap: 0)
        window.contentView?.fill(with: column)
        bar.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        surface.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        if let overlay = surface.contentOverlayView {
            caption.font = .systemFont(ofSize: 22, weight: .semibold)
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
            self, selector: #selector(syncTracks),
            name: AVPlayerItem.mediaSelectionDidChangeNotification, object: item)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(surface)
        player.play()
        if let discover {
            discovery = Task { [weak self] in
                do {
                    let results = try await discover()
                    guard !Task.isCancelled else { return }
                    self?.add(results)
                } catch ClientError.unsupported {
                    return
                } catch {
                    if !Task.isCancelled { self?.status.stringValue = "Subtitle provider unavailable" }
                }
            }
        }
    }

    func close() { window.close() }

    func windowWillClose(_ notification: Notification) {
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
            guard let self, !Task.isCancelled else { return }
            self.audible = group
            self.legible = captions
            if let group, group.options.count > 1 {
                self.audio.removeAllItems()
                for track in group.options {
                    self.audio.menu?.addItem(withTitle: "Audio · \(track.displayName)", action: nil, keyEquivalent: "")
                }
                self.audio.isHidden = false
            }
            if let captions {
                for (i, track) in captions.options.enumerated() {
                    self.choices.menu?.insertItem(
                        withTitle: "Embedded · \(track.displayName)", action: nil,
                        keyEquivalent: "", at: i + 2)
                }
                if self.choices.indexOfSelectedItem > 0 { item.select(nil, in: captions) }
            }
            self.syncTracks()
        }
    }

    @objc private func syncTracks() {
        guard let selection = player.currentItem?.currentMediaSelection else { return }
        if let audible, let selected = selection.selectedMediaOption(in: audible),
            let index = audible.options.firstIndex(of: selected), index < audio.numberOfItems
        {
            audio.selectItem(at: index)
        }
        guard let legible else { return }
        if let selected = selection.selectedMediaOption(in: legible),
            let index = legible.options.firstIndex(of: selected)
        {
            download?.cancel()
            if !track.cues.isEmpty { setTrack([]) }
            choices.selectItem(at: index + 2)
        } else if (2..<(2 + legible.options.count)).contains(choices.indexOfSelectedItem) {
            choices.selectItem(at: 0)
        }
    }

    @objc private func selectAudio() {
        let index = audio.indexOfSelectedItem
        guard let audible, audible.options.indices.contains(index) else { return }
        player.currentItem?.select(audible.options[index], in: audible)
        window.makeFirstResponder(surface)
    }

    @objc private func failed() {
        guard !stopped, status.stringValue != "Playback failed" else { return }
        status.stringValue = "Playback failed"
        alert(
            window, title: "Unable to play this source",
            detail: "Check the connection or choose a compatible stream. Bloodio uses the formats supported by macOS.")
    }

    private func add(_ new: [Subtitle]) {
        if choices.numberOfItems == 0 { choices.addItems(withTitles: ["Subtitles off", "Open subtitle file…"]) }
        var seen = Set(subtitles.map(\.url))
        for sub in new.prefix(500) where Address.publicURL(sub.url) != nil && seen.insert(sub.url).inserted {
            subtitles.append(sub)
            choices.menu?.addItem(withTitle: String(sub.title.prefix(80)), action: nil, keyEquivalent: "")
        }
    }

    @objc private func selectCaption() {
        let index = choices.indexOfSelectedItem
        download?.cancel()
        setTrack([])
        window.makeFirstResponder(surface)
        if let legible {
            if legible.options.indices.contains(index - 2) {
                player.currentItem?.select(legible.options[index - 2], in: legible)
                return
            }
            player.currentItem?.select(nil, in: legible)
        }
        if index == 0 { return }
        if index == 1 {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = ["srt", "vtt"].compactMap { UTType(filenameExtension: $0) }
            panel.beginSheetModal(for: window) { [weak self] response in
                guard response == .OK, let url = panel.url else {
                    self?.choices.selectItem(at: 0)
                    return
                }
                self?.loadSubtitle(url)
            }
        } else {
            let external = index - 2 - (legible?.options.count ?? 0)
            if subtitles.indices.contains(external), let url = Address.publicURL(subtitles[external].url) {
                loadSubtitle(url)
            }
        }
    }

    func loadSubtitle(_ url: URL) {
        download?.cancel()
        download = Task { [weak self] in
            do {
                let cues = try await Playback.captions(at: url)
                guard !Task.isCancelled else { return }
                if url.isFileURL {
                    self?.choices.item(at: 1)?.title = "Change subtitle file…"
                    self?.choices.selectItem(at: 1)
                }
                self?.setTrack(cues)
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.choices.selectItem(at: 0)
                alert(self.window, title: "Unable to open subtitles", detail: ClientError.message(error))
            }
        }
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
