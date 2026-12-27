import AppKit
import UniformTypeIdentifiers

@MainActor
final class Browser: NSObject {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1100, height: 730),
        styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered, defer: false)
    private let root = NSView()
    private let search = NSSearchField()
    private lazy var grid: PosterGrid = {
        let view = PosterGrid(frame: .zero)
        view.open = { [weak self] item in self?.showDetail(item) }
        return view
    }()
    private let state = label("", 13, secondary: true)
    private var catalogView: NSView?
    private var operation: Task<Void, Never>?
    private var player: PlayerWindow?
    private var providers: [String: Addon] = [:]
    private var installed: [Installation] = []
    private let client: Client
    private let defaults: UserDefaults
    private var library: Library { Library(addons: installed.compactMap { providers[$0.key] }, client: client) }
    private var catalogs: [(addon: Addon, catalog: Catalog)] = []
    private var index = 0
    private var genre = ""
    private var titles: [Media] = []
    private var more: ActionButton?
    private var nextSkip: Int?
    private var query = ""
    private var canReturn = false

    init(client: Client = .shared, defaults: UserDefaults = .standard) {
        self.client = client
        self.defaults = defaults
        super.init()
        window.title = "Bloodio"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .black
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 780, height: 560)
        window.isMovableByWindowBackground = true
        window.contentView = root
        window.center()
        search.placeholderString = "Search titles"
        search.setAccessibilityLabel("Search installed catalogs")
        search.sendsWholeSearchString = true
        search.controlSize = .large
        search.target = self
        search.action = #selector(submit)
        let searchWidth = search.widthAnchor.constraint(equalToConstant: 234)
        searchWidth.priority = .defaultHigh
        searchWidth.isActive = true
        search.widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true
        search.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    func start(fresh: Bool = false) {
        if !fresh { installed = Installation.saved(in: defaults) }
        if installed.isEmpty { welcome() } else { restore() }
        window.makeKeyAndOrderFront(nil)
    }

    private func replace(_ view: NSView, inset: CGFloat = 32) {
        for child in root.subviews { child.removeFromSuperview() }
        root.fill(with: view, inset: inset)
    }

    private func welcome() {
        operation?.cancel()
        canReturn = false
        catalogView = nil
        let logo = brand(356)
        let line = label("Browse a catalog or open your own media.", 17, weight: .medium)
        let browse = ActionButton("Browse Cinemeta", primary: true) { [weak self] in self?.install(Addon.cinemeta) }
        let buttons = stack(
            [
                browse,
                ActionButton("Add addon…") { [weak self] in self?.prompt(addon: true) },
                ActionButton("Open file…") { [weak self] in self?.openFile() },
                ActionButton("Open URL…") { [weak self] in self?.openURL() },
            ], horizontal: true, gap: 8)
        let note = label(
            "Cinemeta supplies movie and series details. Install a stream addon for playback.", 12, secondary: true)
        let column = stack([logo, line, buttons, note], gap: 18)
        column.alignment = .centerX
        column.setCustomSpacing(30, after: logo)
        column.setCustomSpacing(26, after: line)
        let page = NSView()
        page.center(column)
        let player = playerButton()
        player.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(player)
        player.topAnchor.constraint(equalTo: page.topAnchor).isActive = true
        player.trailingAnchor.constraint(equalTo: page.trailingAnchor).isActive = true
        replace(page)
    }

    private func playerButton() -> ActionButton {
        let button = ActionButton("Player…", symbol: "play.rectangle") { [weak self] in self?.playerSettings() }
        button.toolTip = "Choose the default player"
        return button
    }

    @objc func playerSettings() {
        window.makeKeyAndOrderFront(nil)
        let dialog = NSAlert()
        let available = MPV.detect() != nil
        dialog.messageText = "Default player"
        dialog.informativeText =
            available
            ? "Bloodio includes subtitle discovery. Choosing mpv sends the selected file or stream address to the installed mpv player."
            : "Bloodio plays files and HTTPS streams. Install mpv in Applications or with Homebrew or MacPorts to use it as your default."
        let choice = Picker(
            "Default player", items: ["Bloodio", available ? "mpv" : "mpv (not found)"],
            selected: available && defaults.bool(forKey: MPV.preference) ? 1 : 0
        ) { _ in }
        choice.autoenablesItems = false
        choice.item(at: 1)?.isEnabled = available
        choice.frame = NSRect(x: 0, y: 0, width: 240, height: 32)
        dialog.accessoryView = choice
        dialog.addButton(withTitle: "Save")
        dialog.addButton(withTitle: "Cancel")
        dialog.beginSheetModal(for: window) { [defaults] response in
            if response == .alertFirstButtonReturn {
                defaults.set(available && choice.indexOfSelectedItem == 1, forKey: MPV.preference)
            }
        }
    }

    private func loading(_ text: String) {
        let spinner = NSProgressIndicator()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.startAnimation(nil)
        let view = NSView()
        let cancel = ActionButton("Cancel") { [weak self] in self?.home() }
        let box = stack([brand(180), stack([spinner, label(text)], horizontal: true), cancel], gap: 20)
        box.alignment = .centerX
        view.center(box)
        replace(view)
    }

    private func restore() {
        operation?.cancel()
        loading("Loading addons…")
        let records = installed
        operation = Task { [weak self, client] in
            let loaded = await withTaskGroup(of: (String, Addon?).self) { group in
                for record in records {
                    group.addTask { (record.key, try? await client.load(record.address())) }
                }
                var values = [String: Addon]()
                for await (key, addon) in group { values[key] = addon }
                return values
            }
            guard let self, !Task.isCancelled else { return }
            self.providers = loaded
            self.home()
        }
    }

    private func install(_ link: String) {
        guard let address = try? Address.manifest(link) else {
            alert(
                window, title: "Check the addon link",
                detail: "Paste a full https:// or stremio:// link ending in /manifest.json.")
            return
        }
        guard installed.count < 16, !providers.values.contains(where: { $0.url == address }),
            !installed.contains(where: { $0.key == address.absoluteString })
        else {
            alert(
                window, title: "Unable to add this provider",
                detail: "Check for an existing installation or remove an addon. Bloodio supports 16 installations.")
            return
        }
        operation?.cancel()
        loading("Checking \(address.host ?? "provider")…")
        operation = Task { [weak self, client] in
            do {
                let addon = try await client.load(address)
                guard let self, !Task.isCancelled else { return }
                let record = try Installation.install(addon, in: self.defaults)
                self.installed.append(record)
                self.providers[record.key] = addon
                self.home()
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.showAddons()
                alert(self.window, title: "Couldn’t add provider", detail: ClientError.message(error))
            }
        }
    }

    private func remove(_ record: Installation) {
        do {
            try record.remove(from: defaults)
            providers.removeValue(forKey: record.key)
            installed.removeAll { $0.key == record.key }
            Artwork.clear()
            catalogView = nil
            grid.display([])
            titles = []
            catalogs = []
            showAddons()
        } catch { alert(window, title: "Couldn’t remove provider", detail: ClientError.message(error)) }
    }

    @objc func showAddons() {
        operation?.cancel()
        window.makeKeyAndOrderFront(nil)
        canReturn = true
        let back = ActionButton("Back", symbol: "chevron.left") { [weak self] in self?.back() }
        let actions = stack(
            [
                brand(150), back, NSView(),
                ActionButton("Reload") { [weak self] in self?.restore() },
                ActionButton("Add addon…", symbol: "plus", primary: true) { [weak self] in self?.prompt(addon: true) },
            ], horizontal: true)
        let note = label(
            "Only install providers you trust. They can see your IP address, searches and requested titles.", 13,
            secondary: true)
        var rows: [NSView] = []
        for item in installed {
            let info = providers[item.key] == nil ? "\(item.host)    ·    Unavailable" : item.host
            let row = stack(
                [
                    stack([label(item.name, 16, weight: .medium), label(info, 13, secondary: true)], gap: 4),
                    NSView(), ActionButton("Remove") { [weak self] in self?.remove(item) },
                ], horizontal: true)
            rows.append(row)
        }
        for (link, name, summary) in [
            (Addon.cinemeta, "Cinemeta", "Movie and series catalogs, search and metadata"),
            (Addon.openSubtitles, "OpenSubtitles", "Subtitles for supported IMDb titles"),
        ] where !installed.contains(where: { $0.key == link }) {
            let row = stack(
                [
                    stack([label(name, 16, weight: .medium), label(summary, 13, secondary: true)], gap: 4),
                    NSView(), ActionButton("Install") { [weak self] in self?.install(link) },
                ], horizontal: true)
            rows.append(row)
        }
        let list = stack(rows, gap: 26)
        let scroll = scrolling(list)
        for row in rows { row.widthAnchor.constraint(equalTo: list.widthAnchor).isActive = true }
        let intro = stack([label("Addons", 26, weight: .bold), note], gap: 8)
        let column = stack([actions, intro, scroll], gap: 28)
        actions.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        scroll.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        replace(column)
    }

    private func home() {
        operation?.cancel()
        catalogs = library.addons.flatMap { addon in
            addon.catalogs.filter(\.browsable).map { (addon, $0) }
        }
        if installed.isEmpty {
            welcome()
            return
        }
        guard !providers.isEmpty else {
            showAddons()
            return
        }
        index = 0
        genre = ""
        search.stringValue = ""
        submit()
    }

    private func browse() {
        operation?.cancel()
        canReturn = false
        let header = stack(
            [
                brand(150), NSView(), search, playerButton(),
                ActionButton("Open…", symbol: "folder") { [weak self] in self?.openFile() },
                ActionButton("Addons", symbol: "puzzlepiece.extension") { [weak self] in self?.showAddons() },
            ], horizontal: true)
        var controls: [NSView] = []
        more = nil
        if !query.isEmpty {
            controls.append(label("Search results", 24, weight: .bold))
            controls.append(
                ActionButton("Clear") { [weak self] in
                    self?.search.stringValue = ""
                    self?.submit()
                })
        } else if catalogs.indices.contains(index) {
            let catalog = catalogs[index].catalog
            let names = catalogs.map { addon, cat in
                "\(cat.type.capitalized) · \(cat.name ?? cat.id) — \(addon.name)"
            }
            controls.append(
                Picker("Catalog", items: names, selected: index) { [weak self] choice in
                    self?.index = choice
                    self?.genre = ""
                    self?.browse()
                })
            if !catalog.genres.isEmpty {
                let required = catalog.genreRequired
                if required && genre.isEmpty { genre = catalog.genres[0] }
                let values = (required ? [] : [""]) + catalog.genres
                let names = values.map { $0.isEmpty ? "All genres" : $0 }
                controls.append(
                    Picker("Filter", items: names, selected: values.firstIndex(of: genre) ?? 0) { [weak self] i in
                        self?.genre = values[i]
                        self?.load(reset: true)
                    })
            }
            if catalog.paged {
                more = ActionButton("Load more") { [weak self] in self?.load(reset: false) }
            }
        }
        controls += [NSView(), state]
        if let more { controls.append(more) }
        controls.append(ActionButton("Refresh") { [weak self] in self?.load(reset: true) })
        let filters = stack(controls, horizontal: true)
        let column = stack([header, filters, grid], gap: 24)
        for row in [header, filters, grid] { row.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true }
        catalogView = column
        replace(column)
        load(reset: true)
    }

    @objc private func submit() {
        query = search.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        browse()
    }

    private func showCount() {
        more?.isEnabled = nextSkip != nil
        state.stringValue = titles.isEmpty ? "No titles found" : "\(titles.count) titles"
    }

    private func load(reset: Bool) {
        guard reset || nextSkip != nil else { return }
        operation?.cancel()
        more?.isEnabled = false
        if reset {
            nextSkip = nil
            titles = []
            grid.display([])
        }
        let text = query
        let skip = nextSkip ?? 0
        let library = self.library
        var endpoint: URL?
        if text.isEmpty {
            guard catalogs.indices.contains(index) else {
                state.stringValue = "Search or install a catalog addon."
                return
            }
            let (addon, catalog) = catalogs[index]
            var extras = [String: String]()
            if !genre.isEmpty { extras["genre"] = genre }
            if !reset { extras["skip"] = String(skip) }
            endpoint = addon.endpoint("catalog", catalog.type, catalog.id, extras: extras)
            guard endpoint != nil else {
                state.stringValue = "Unsupported catalog filter"
                return
            }
        }
        state.stringValue = "Loading…"
        operation = Task { [weak self] in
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
                var seen = Set(self.titles.map { $0.type + "\0" + $0.id })
                let fresh = page.filter { seen.insert($0.type + "\0" + $0.id).inserted }
                self.titles += fresh.prefix(2000 - self.titles.count)
                self.nextSkip = !fresh.isEmpty && self.titles.count < 2000 ? next : nil
                if !fresh.isEmpty { self.grid.display(self.titles, reset: reset) }
                self.showCount()
            } catch {
                guard !Task.isCancelled else { return }
                self?.state.stringValue = ClientError.message(error)
                self?.more?.isEnabled = self?.nextSkip != nil
            }
        }
    }

    func back() {
        guard canReturn else { return }
        operation?.cancel()
        if let catalogView {
            canReturn = false
            replace(catalogView)
            if titles.isEmpty { load(reset: true) } else { showCount() }
        } else if providers.isEmpty {
            welcome()
        } else {
            home()
        }
    }

    @objc func focusSearch() {
        window.makeKeyAndOrderFront(nil)
        if !providers.isEmpty {
            if canReturn { back() }
            window.makeFirstResponder(search)
            search.selectText(nil)
        } else {
            showAddons()
        }
    }

    private func showDetail(_ item: Media) {
        operation?.cancel()
        canReturn = true
        let provider = query.isEmpty ? catalogs[index].addon : nil
        let detail = Detail(item: item, library: library)
        detail.back = { [weak self] in self?.back() }
        detail.manage = { [weak self] in self?.showAddons() }
        detail.play = { [weak self] url, title, inline, discover in
            self?.play(url, title, inline: inline, discover: discover)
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

    private func prompt(addon: Bool) {
        let dialog = NSAlert()
        dialog.messageText = addon ? "Install an addon" : "Open a stream"
        dialog.informativeText =
            addon
            ? "Enter the provider’s HTTPS or stremio:// manifest link. Installed addons can receive searches and title IDs. Custom links are stored in Keychain."
            : "Enter an HTTPS media URL. Bloodio plays the formats supported by macOS, including HLS and MP4."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 418, height: 26))
        field.placeholderString = addon ? "https://example.org/manifest.json" : "https://example.org/stream.m3u8"
        field.setAccessibilityLabel(addon ? "Manifest URL" : "Media URL")
        dialog.accessoryView = field
        dialog.addButton(withTitle: addon ? "Install" : "Play")
        dialog.addButton(withTitle: "Cancel")
        dialog.window.initialFirstResponder = field
        dialog.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            let link = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if addon {
                self.install(link)
            } else if let url = Address.publicURL(link) {
                self.play(url, url.host ?? "Bloodio")
            } else {
                alert(self.window, title: "Check the address", detail: ClientError.url.localizedDescription)
            }
        }
    }

    func play(_ url: URL, _ title: String, inline: [Subtitle] = [], discover: (() async throws -> [Subtitle])? = nil) {
        if defaults.bool(forKey: MPV.preference) {
            let fallback = { [weak self] in
                guard let self else { return }
                let dialog = NSAlert()
                dialog.messageText = "mpv couldn’t open this source"
                dialog.informativeText = "Check your mpv installation or try the built-in player."
                dialog.addButton(withTitle: "Play in Bloodio")
                dialog.addButton(withTitle: "Cancel")
                dialog.beginSheetModal(for: self.window) { [weak self] response in
                    if response == .alertFirstButtonReturn {
                        self?.playNative(url, title, inline: inline, discover: discover)
                    }
                }
            }
            guard let executable = MPV.detect() else { return fallback() }
            do {
                let process = try MPV.command(url, executable: executable)
                process.terminationHandler = { process in
                    if process.terminationReason == .exit && process.terminationStatus != 0 {
                        Task { @MainActor in fallback() }
                    }
                }
                try process.run()
                player?.close()
                player = nil
            } catch { fallback() }
            return
        }
        playNative(url, title, inline: inline, discover: discover)
    }

    private func playNative(_ url: URL, _ title: String, inline: [Subtitle], discover: (() async throws -> [Subtitle])?)
    {
        do {
            player?.close()
            player = try PlayerWindow(url: url, name: title, inline: inline, discover: discover)
            player?.onClose = { [weak self] in self?.player = nil }
        } catch { alert(window, title: "Couldn’t open media", detail: ClientError.message(error)) }
    }
}
