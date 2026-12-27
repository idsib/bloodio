import AppKit
import UniformTypeIdentifiers

enum Destination: Int, CaseIterable {
    case home, discover, library, addons, settings

    var title: String { ["Home", "Discover", "Library", "Addons", "Settings"][rawValue] }
    var icon: String { ["house", "compass", "bookmark", "puzzle", "settings"][rawValue] }
}

@MainActor
final class Browser: NSObject {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1100, height: 730),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered, defer: false)
    private let sidebar = NSView()
    private let content = NSView()
    private var destination = Destination.home
    private var previous = Destination.home
    private var detailOpen = false
    private var discovery: Discover?
    private var player: PlayerWindow?
    var operation: Task<Void, Never>?
    var providers = [String: Addon]()
    var installed = [Installation]()
    let client: Client
    let defaults: UserDefaults
    let profiles: Profiles
    var settingsSection = SettingsSection.preferences
    var library: Library { Library(addons: installed.compactMap { providers[$0.key] }, client: client) }
    var feeds: [Feed] {
        Feed.all(installed.compactMap { record in providers[record.key].map { (record.key, $0) } })
    }

    init(client: Client = .shared, defaults: UserDefaults = .standard) {
        self.client = client
        self.defaults = defaults
        profiles = Profiles(defaults)
        super.init()
        window.title = "Bloodio"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 780, height: 560)
        window.isMovableByWindowBackground = true
        let root = stack([sidebar, content], horizontal: true, gap: 0)
        window.contentView = root
        NSLayoutConstraint.activate([
            sidebar.widthAnchor.constraint(equalToConstant: 178),
            sidebar.heightAnchor.constraint(equalTo: root.heightAnchor),
            content.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -178),
            content.heightAnchor.constraint(equalTo: root.heightAnchor),
        ])
        applyAppearance()
        window.center()
    }

    func applyAppearance() {
        let light = defaults.bool(forKey: "lightAppearance")
        Hero.current = light ? .light : .dark
        window.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
        window.backgroundColor = NSColor(hero: Hero.current.background)
        sidebar.wantsLayer = true
        sidebar.layer?.backgroundColor = NSColor(hero: Hero.current.surface).cgColor
        discovery = nil
    }

    func start(fresh: Bool = false) {
        if !fresh { installed = Installation.saved(in: defaults) }
        let landing = Destination(rawValue: defaults.integer(forKey: "startPage")) ?? .home
        if installed.isEmpty { go(landing) } else { restore(then: landing) }
        window.makeKeyAndOrderFront(nil)
        if profiles.unreadable {
            alert(window, title: "Profiles unavailable", detail: Profiles.Failure.unavailable.localizedDescription)
        }
    }

    private func navigation() {
        for view in sidebar.subviews { view.removeFromSuperview() }
        let logo = brand(122)
        let masthead = NSView()
        masthead.center(logo)
        masthead.heightAnchor.constraint(equalToConstant: 44).isActive = true
        let buttons = Destination.allCases.map { page in
            let selected = page == destination
            let button = ActionButton(
                page.title, symbol: page.icon,
                style: selected ? Hero.current.selected : Hero.current.tab, leading: true
            ) { [weak self] in self?.go(page) }
            button.setAccessibilitySelected(selected)
            button.toolTip = "\(page.title)  ⌘\(page.rawValue + 1)"
            return button
        }
        let spacer = NSView()
        let local = ActionButton("Open file…", symbol: "folder-open", style: Hero.current.ghost, leading: true) {
            [weak self] in self?.openFile()
        }
        let link = ActionButton("Open URL…", symbol: "link", style: Hero.current.ghost, leading: true) { [weak self] in
            self?.openURL()
        }
        let profile = ActionButton(
            profiles.current.name, symbol: "circle-user", style: Hero.current.button, leading: true
        ) { [weak self] in
            self?.settingsSection = .account
            self?.go(.settings)
        }
        profile.setAccessibilityLabel("Manage profiles: \(profiles.current.name)")
        profile.toolTip = "Manage profiles"
        let menu = column([masthead] + buttons + [spacer, local, link, profile], gap: 5)
        menu.setCustomSpacing(20, after: masthead)
        menu.setCustomSpacing(16, after: link)
        sidebar.fill(with: menu, inset: 12)
        sidebar.setAccessibilityLabel("Navigation")
    }

    func replace(_ view: NSView) {
        for view in content.subviews { view.removeFromSuperview() }
        content.fill(with: view, inset: 24)
    }

    func resetCatalogs() {
        discovery = nil
        Artwork.clear()
    }

    func go(_ page: Destination, feed: Feed? = nil) {
        operation?.cancel()
        operation = nil
        detailOpen = false
        if destination != page { previous = destination }
        destination = page
        navigation()
        window.title = "Bloodio — \(page.title)"
        let compact = defaults.bool(forKey: "compactPosters")
        let artwork = installed.contains { $0.key == Addon.cinemeta }
        switch page {
        case .home:
            if installed.isEmpty && profiles.records.isEmpty {
                welcome()
            } else {
                let board = Board(feeds: feeds, profiles: profiles, client: client, compact: compact, artwork: artwork)
                board.open = { [weak self] item, addon in self?.showDetail(item, provider: addon) }
                board.discover = { [weak self] feed in self?.go(.discover, feed: feed) }
                board.search = { [weak self] in self?.focusSearch() }
                board.library = { [weak self] in self?.go(.library) }
                replace(board)
            }
        case .discover:
            guard !providers.isEmpty else {
                let action = ActionButton("Browse Cinemeta", primary: true) { [weak self] in
                    self?.install(Addon.cinemeta)
                }
                let manage = ActionButton("Manage addons…") { [weak self] in self?.go(.addons) }
                let view = NSView()
                let group = stack(
                    [
                        heading("Discover"), label("Install a catalog to search for titles.", secondary: true),
                        stack(artwork ? [manage] : [action, manage], horizontal: true),
                    ], gap: 18)
                group.alignment = .centerX
                view.center(group)
                replace(view)
                return
            }
            if discovery == nil || feed != nil {
                discovery = Discover(library: library, feeds: feeds, selected: feed, defaults: defaults)
                discovery?.open = { [weak self] item, addon in self?.showDetail(item, provider: addon) }
            }
            if let discovery { replace(discovery) }
        case .library:
            let view = LibraryPage(profiles: profiles, compact: compact, artwork: artwork)
            view.open = { [weak self] item in self?.showDetail(item, provider: nil) }
            replace(view)
        case .addons: addonPage()
        case .settings: settingsPage()
        }
    }

    private func welcome() {
        let logo = brand(356)
        let line = label("Browse a catalog or open your own media.", 17, weight: .medium)
        let browse = ActionButton("Browse Cinemeta", symbol: "compass", primary: true) { [weak self] in
            self?.install(Addon.cinemeta)
        }
        let add = ActionButton("Add addon…", symbol: "plus") { [weak self] in self?.prompt(addon: true) }
        let actions = stack([browse, add], horizontal: true)
        let note = label("Cinemeta provides details. Install a stream addon for playback.", 13, secondary: true)
        let intro = stack([logo, line, actions, note], gap: 18)
        intro.alignment = .centerX
        intro.setCustomSpacing(32, after: logo)
        intro.setCustomSpacing(26, after: line)
        let page = NSView()
        page.center(intro)
        let button = ActionButton("Player…", symbol: "play") { [weak self] in self?.playerSettings() }
        button.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(button)
        button.topAnchor.constraint(equalTo: page.topAnchor).isActive = true
        button.trailingAnchor.constraint(equalTo: page.trailingAnchor).isActive = true
        replace(page)
    }

    func back() {
        if detailOpen {
            go(destination)
        } else if previous != destination {
            go(previous)
        } else if destination != .home {
            go(.home)
        }
    }

    @objc func navigate(_ sender: NSMenuItem) {
        guard let page = Destination(rawValue: sender.tag) else { return }
        window.makeKeyAndOrderFront(nil)
        go(page)
    }

    @objc func showAddons() {
        window.makeKeyAndOrderFront(nil)
        go(.addons)
    }
    @objc func showSettings() {
        window.makeKeyAndOrderFront(nil)
        go(.settings)
    }
    @objc func focusSearch() {
        window.makeKeyAndOrderFront(nil)
        go(.discover)
        discovery?.focus()
    }

    func showDetail(_ item: Media, provider: Addon?) {
        detailOpen = true
        let detail = Detail(item: item, library: library, profiles: profiles)
        detail.back = { [weak self] in self?.back() }
        detail.manage = { [weak self] in self?.showAddons() }
        detail.play = { [weak self] url, title, inline, context in
            self?.play(url, title, inline: inline, media: context.map { (item, $0.videoID) }, context: context)
        }
        replace(detail)
        detail.load(provider: provider)
    }

    @objc func openFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .audiovisualContent, .audio]
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.play(url, url.lastPathComponent)
        }
    }

    @objc func openURL() { prompt(addon: false) }

    func prompt(addon: Bool, replacing: Installation? = nil) {
        let dialog = NSAlert()
        dialog.messageText = replacing != nil ? "Configure addon" : addon ? "Install an addon" : "Open a stream"
        dialog.informativeText =
            replacing != nil
            ? "Paste the new configured manifest from \(replacing!.host). The existing link stays in place until the new one is verified."
            : addon
                ? "Enter the provider’s HTTPS or stremio:// manifest link. Installed addons can receive searches and title IDs. Custom links are stored in Keychain."
                : "Enter an HTTPS media URL. Bloodio plays the formats supported by macOS, including HLS and MP4."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 418, height: 26))
        field.placeholderString = addon ? "https://example.org/manifest.json" : "https://example.org/stream.m3u8"
        field.setAccessibilityLabel(addon ? "Manifest URL" : "Media URL")
        dialog.accessoryView = field
        dialog.addButton(withTitle: replacing != nil ? "Save" : addon ? "Install" : "Play")
        dialog.addButton(withTitle: "Cancel")
        dialog.window.initialFirstResponder = field
        dialog.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            let link = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if addon {
                self.install(link, replacing: replacing)
            } else if let url = Address.publicURL(link) {
                self.play(url, url.host ?? "Bloodio")
            } else {
                alert(self.window, title: "Check the address", detail: ClientError.url.localizedDescription)
            }
        }
    }

    func stopPlayback() { player?.close() }

    func play(
        _ url: URL, _ title: String, inline: [Subtitle] = [], media: (Media, String)? = nil,
        context: PlaybackContext? = nil
    ) {
        let start =
            media.flatMap { item, video -> Int? in
                guard profiles.current.resume, let record = profiles.record(item), record.videoID == video else {
                    return nil
                }
                return record.position
            } ?? 0
        let native = { [weak self] in
            self?.playNative(url, title, inline: inline, media: media, start: start, context: context)
        }
        guard defaults.bool(forKey: MPV.preference) else {
            native()
            return
        }
        let fallback = { [weak self] in
            guard let self else { return }
            let dialog = NSAlert()
            dialog.messageText = "mpv couldn’t open this source"
            dialog.informativeText = "Check your mpv installation or try the built-in player."
            dialog.addButton(withTitle: "Play in Bloodio")
            dialog.addButton(withTitle: "Cancel")
            dialog.beginSheetModal(for: self.window) { response in
                if response == .alertFirstButtonReturn { native() }
            }
        }
        guard let executable = MPV.detect() else { return fallback() }
        do {
            let process = try MPV.command(url, executable: executable, start: start)
            process.terminationHandler = { process in
                if process.terminationReason == .exit && process.terminationStatus != 0 {
                    Task { @MainActor in fallback() }
                }
            }
            try process.run()
            stopPlayback()
        } catch { fallback() }
    }

    private func playNative(
        _ url: URL, _ title: String, inline: [Subtitle], media: (Media, String)?, start: Int,
        context: PlaybackContext?
    ) {
        do {
            stopPlayback()
            let options = PlayerOptions(defaults)
            let memory = media.flatMap { TrackMemory(profiles, media: $0.0) }
            let next = try PlayerWindow(
                url: url, name: title, inline: inline, options: options, start: start, context: context, memory: memory)
            player = next
            if let (item, video) = media, profiles.current.remember {
                let profile = profiles.current.id
                next.onProgress = { [weak self] position, duration in
                    guard let self, self.profiles.current.id == profile else { return true }
                    do {
                        return try self.profiles.progress(item, video: video, position: position, duration: duration)
                    } catch {
                        alert(self.window, title: "Couldn’t save progress", detail: error.localizedDescription)
                        return true
                    }
                }
            }
            next.onClose = { [weak self] in
                guard let self else { return }
                self.player = nil
                if let detail = self.content.subviews.first as? Detail {
                    detail.refreshActions()
                } else if self.destination == .library || self.destination == .home {
                    self.go(self.destination)
                }
            }
        } catch { alert(window, title: "Couldn’t open media", detail: ClientError.message(error)) }
    }
}
