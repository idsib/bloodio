import AVKit
import UniformTypeIdentifiers

@MainActor
final class PlayerWindow: NSObject, NSWindowDelegate {
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 960, height: 594),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered, defer: false)
    private let surface = AVPlayerView()
    private let player: AVPlayer
    private let caption = NSTextField(wrappingLabelWithString: "")
    private let status = label("Loading…", 13, secondary: true)
    private let choices = NSPopUpButton(frame: .zero, pullsDown: false)
    private var subtitles: [Subtitle] = []
    private var watch: NSKeyValueObservation?
    private var boundary: Any?
    private var track = Timeline(cues: [])
    private var discovery: Task<Void, Never>?
    private var download: Task<Void, Never>?
    private var stopped = false

    init(url: URL, name: String, inline: [Subtitle] = [], discover: (() async throws -> [Subtitle])? = nil) throws {
        let item = try Playback.item(url)
        player = AVPlayer(playerItem: item)
        super.init()
        window.isReleasedWhenClosed = false
        window.backgroundColor = .black
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.title = name
        window.minSize = NSSize(width: 520, height: 350)
        window.delegate = self
        surface.player = player
        surface.controlsStyle = .floating
        surface.showsFullScreenToggleButton = true
        surface.allowsPictureInPicturePlayback = true
        choices.target = self
        choices.action = #selector(selectCaption)
        choices.setAccessibilityLabel("External subtitles")
        choices.widthAnchor.constraint(lessThanOrEqualToConstant: 290).isActive = true
        add(inline)
        let bar = stack([brand(120), status, NSView(), choices], horizontal: true)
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
                case .readyToPlay: self.status.stringValue = ""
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
        window.center()
        window.makeKeyAndOrderFront(nil)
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
        watch = nil
        NotificationCenter.default.removeObserver(self)
        setTrack([])
        player.pause()
        player.replaceCurrentItem(with: nil)
        surface.player = nil
    }

    @objc private func failed() {
        guard !stopped else { return }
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
        if index == 0 { return }
        if index == 1 {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = ["srt", "vtt"].compactMap { UTType(filenameExtension: $0) }
            panel.beginSheetModal(for: window) { [weak self] response in
                guard response == .OK, let url = panel.url else {
                    self?.choices.selectItem(at: 0)
                    return
                }
                self?.load(url)
            }
        } else if subtitles.indices.contains(index - 2), let url = Address.publicURL(subtitles[index - 2].url) {
            load(url)
        }
    }

    private func load(_ url: URL) {
        download = Task { [weak self] in
            do {
                let cues = try await Playback.captions(at: url)
                guard !Task.isCancelled else { return }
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
