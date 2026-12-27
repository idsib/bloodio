import AppKit

enum SettingsSection: String, CaseIterable {
    case preferences = "Preferences"
    case content = "Content"
    case player = "Player"
    case integrations = "Integrations"
    case playback = "Playback & App"
    case streaming = "Streaming"
    case account = "Account"
    case shortcuts = "Shortcuts"
    case updates = "Updates"

    var icon: String {
        switch self {
        case .preferences: "sliders-horizontal"
        case .content: "layout-grid"
        case .player: "play"
        case .integrations: "link"
        case .playback: "monitor"
        case .streaming: "wifi"
        case .account: "users"
        case .shortcuts: "keyboard"
        case .updates: "cloud-download"
        }
    }
}

private final class SettingsView: NSView {
    let rail: NSScrollView
    let sectionPicker: Picker

    init(section: SettingsSection, rows: [NSView], select: @escaping (SettingsSection) -> Void) {
        let all = SettingsSection.allCases
        let buttons = all.map { item in
            let button = ActionButton(
                item.rawValue, symbol: item.icon,
                style: item == section ? Hero.current.selected : Hero.current.tab, leading: true
            ) { select(item) }
            button.setAccessibilitySelected(item == section)
            return button
        }
        rail = scrolling(column(buttons, gap: 4))
        sectionPicker = Picker(
            "Settings section", items: all.map(\.rawValue), selected: all.firstIndex(of: section) ?? 0
        ) { select(all[$0]) }
        super.init(frame: .zero)
        let header = stack([heading("Settings"), NSView(), sectionPicker], horizontal: true)
        let detail = scrolling(column([heading(section.rawValue, section: true)] + rows, gap: 14))
        let area = stack([rail, detail], horizontal: true, gap: 22)
        area.distribution = .fill
        detail.setContentHuggingPriority(.init(1), for: .horizontal)
        let width = rail.widthAnchor.constraint(equalToConstant: 205)
        width.priority = .defaultHigh
        width.isActive = true
        rail.heightAnchor.constraint(equalTo: area.heightAnchor).isActive = true
        detail.heightAnchor.constraint(equalTo: area.heightAnchor).isActive = true
        fill(with: column([header, area], gap: 22))
    }

    required init?(coder: NSCoder) { nil }
    override func layout() {
        let narrow = bounds.width < 710
        if rail.isHidden != narrow { rail.isHidden = narrow }
        if sectionPicker.isHidden == narrow { sectionPicker.isHidden = !narrow }
        super.layout()
    }
}

extension Browser {
    func settingsPage() {
        let view = SettingsView(section: settingsSection, rows: settingsRows()) { [weak self] page in
            self?.settingsSection = page
            self?.go(.settings)
        }
        replace(view)
    }

    private func playerPicker(saveImmediately: Bool) -> Picker {
        let available = MPV.detect() != nil
        let choice = Picker(
            "Default player", items: ["Bloodio", available ? "mpv" : "mpv (not found)"],
            selected: available && defaults.bool(forKey: MPV.preference) ? 1 : 0
        ) { [defaults] i in
            if saveImmediately { defaults.set(available && i == 1, forKey: MPV.preference) }
        }
        choice.autoenablesItems = false
        choice.item(at: 1)?.isEnabled = available
        return choice
    }

    @objc func playerSettings() {
        window.makeKeyAndOrderFront(nil)
        let dialog = NSAlert()
        dialog.messageText = "Default player"
        let choice = playerPicker(saveImmediately: false)
        dialog.informativeText =
            choice.item(at: 1)?.isEnabled == true
            ? "Choosing mpv sends the selected file or stream address to the installed mpv player."
            : "Bloodio plays files and HTTPS streams. Install mpv in Applications or with Homebrew or MacPorts to use it as your default."
        choice.frame = NSRect(x: 0, y: 0, width: 240, height: 32)
        dialog.accessoryView = choice
        dialog.addButton(withTitle: "Save")
        dialog.addButton(withTitle: "Cancel")
        dialog.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            self.defaults.set(choice.indexOfSelectedItem == 1, forKey: MPV.preference)
            if self.window.contentView?.subviews.last?.subviews.first is SettingsView { self.settingsPage() }
        }
    }

    private func profileChange(_ change: () throws -> Void) {
        do {
            try change()
            go(.settings)
        } catch { alert(window, title: "Couldn’t save changes", detail: error.localizedDescription) }
    }

    private func settingsRows() -> [NSView] {
        let prefs = defaults
        let options = PlayerOptions(prefs)
        func row(_ title: String, _ detail: String, _ control: NSView) -> NSView {
            heroCard(settingRow(title, detail, control: control))
        }
        func number(_ title: String, _ key: String, _ choices: [Int], _ selected: Int, _ unit: String) -> Picker {
            Picker(
                title, items: choices.map { $0 == 0 ? "Automatic" : "\($0) \(unit)" },
                selected: choices.firstIndex(of: selected) ?? 0
            ) {
                prefs.set(choices[$0], forKey: key)
            }
        }
        func option(_ title: String, _ detail: String, _ path: WritableKeyPath<LocalProfile, Bool>) -> NSView {
            row(
                title, detail,
                HeroSwitch(title, on: profiles.current[keyPath: path]) { [weak self] value in
                    guard let self else { return }
                    self.profileChange { try self.profiles.edit { $0[keyPath: path] = value } }
                })
        }
        switch settingsSection {
        case .preferences:
            let appearance = Picker(
                "Appearance", items: ["Dark", "Light"], selected: prefs.bool(forKey: "lightAppearance") ? 1 : 0
            ) { [weak self] i in
                prefs.set(i == 1, forKey: "lightAppearance")
                self?.applyAppearance()
                self?.go(.settings)
            }
            let start = Picker(
                "Start page", items: ["Home", "Discover", "Library"], selected: prefs.integer(forKey: "startPage")
            ) {
                prefs.set($0, forKey: "startPage")
            }
            return [
                row("Appearance", "BloodHeroUI · Blood Red", appearance),
                row("Start page", "Where Bloodio opens on launch.", start),
            ]
        case .content:
            let compact = HeroSwitch("Compact posters", on: prefs.bool(forKey: "compactPosters")) { [weak self] value in
                prefs.set(value, forKey: "compactPosters")
                self?.resetCatalogs()
            }
            let clear = ActionButton("Clear history", style: Hero.current.remove) { [weak self] in self?.clearHistory()
            }
            return [
                option(
                    "Recommendations", "Use this profile’s favorite genres to suggest titles on Home.",
                    \.recommendations),
                row("Compact posters", "Fit more titles in each row.", compact),
                row("Watch history", "Keep saved titles and clear progress for \(profiles.current.name).", clear),
            ]
        case .player:
            let automatic = HeroSwitch("Find subtitles", on: options.discoverSubtitles) {
                prefs.set(!$0, forKey: "disableSubtitleSearch")
            }
            let languages = options.languages
            let forced = HeroSwitch("Use Forced Subtitles", on: languages.useForced) {
                prefs.set($0, forKey: LanguagePreferences.forcedKey)
            }
            let filter = HeroSwitch("Show Only Preferred Languages", on: languages.preferredOnly) {
                prefs.set($0, forKey: LanguagePreferences.preferredOnlyKey)
            }
            let hint = wrapping("Choose a preferred or secondary subtitle language first.")
            func refreshFilter() {
                filter.isEnabled = !LanguagePreferences(prefs).preferred.isEmpty
                hint.isHidden = filter.isEnabled
            }
            refreshFilter()
            func language(_ name: String, _ key: String, _ selected: String?, _ special: [String]) -> NSView {
                let codes = special + Languages.options.map(\.code)
                let picker = Picker(
                    name, items: codes.map { Languages.label($0) },
                    selected: codes.firstIndex(of: selected ?? "none") ?? 0
                ) { i in
                    if codes[i] == "none" { prefs.removeObject(forKey: key) } else { prefs.set(codes[i], forKey: key) }
                    refreshFilter()
                }
                return row(name, "", picker)
            }
            return [
                row(
                    "Default player",
                    "mpv receives the media address. Watch history and subtitle discovery use Bloodio.",
                    playerPicker(saveImmediately: true)),
                language(
                    "Preferred Audio Language", LanguagePreferences.audioKey, languages.audio,
                    ["default", "device", "original"]),
                language(
                    "Secondary Audio Language", LanguagePreferences.secondAudioKey, languages.secondAudio,
                    ["none", "original"]),
                heading("Subtitles", section: true),
                row(
                    "Find subtitles",
                    "Send the video ID, filename, size and movie hash when available to installed subtitle addons.",
                    automatic),
                language(
                    "Preferred Language", LanguagePreferences.subtitleKey, languages.subtitle,
                    ["none", "device", "forced"]),
                language(
                    "Secondary Preferred Language", LanguagePreferences.secondSubtitleKey, languages.secondSubtitle,
                    ["none", "forced"]),
                row(
                    "Use Forced Subtitles",
                    "When audio matches, show only translated dialogue and signs marked as forced.", forced),
                row(
                    "Show Only Preferred Languages",
                    "Keep the current selection and tracks with unknown languages visible.", filter),
                hint,
                row(
                    "Subtitle size", "For external subtitles.",
                    number("Subtitle size", "captionSize", [18, 22, 26, 32], options.caption, "pt")),
            ]
        case .integrations: return traktRows()
        case .playback:
            let pause = HeroSwitch("Pause when minimized", on: options.pauseWhenMinimized) {
                prefs.set($0, forKey: "pauseWhenMinimized")
            }
            return [
                option(
                    "Remember progress", "Save viewing progress locally for catalog titles in the built-in player.",
                    \.remember),
                option(
                    "Resume playback", "Return to the last episode and saved position when you play a title.", \.resume),
                row("Pause when minimized", "Pause the built-in player when its window is minimized.", pause),
            ]
        case .streaming:
            return [
                row(
                    "Forward buffer", "How far ahead AVFoundation should load network media.",
                    number("Forward buffer", "bufferSeconds", [3, 6, 12, 24], options.buffer, "s")),
                row(
                    "Peak bitrate", "Preferred limit for adaptive HLS streams.",
                    number("Peak bitrate", "megabits", [0, 3, 6, 12, 25], options.bitrate, "Mbps")),
                wrapping(
                    "These preferences take effect on the next stream. AVFoundation may adjust them to the media and connection."
                ),
            ]
        case .account:
            let active = Picker("Active profile", items: profiles.all.map(\.name), selected: profiles.selected) {
                [weak self] i in
                guard let self, i != self.profiles.selected else { return }
                self.stopPlayback()
                self.resetCatalogs()
                self.profileChange { try self.profiles.select(i) }
            }
            let create = ActionButton("Add profile", symbol: "user-plus", primary: true) { [weak self] in
                self?.nameProfile(create: true)
            }
            create.isEnabled = profiles.all.count < 8
            let rename = ActionButton("Rename", symbol: "pencil") { [weak self] in self?.nameProfile(create: false) }
            let remove = ActionButton("Delete", style: Hero.current.remove) { [weak self] in self?.deleteProfile() }
            remove.isEnabled = profiles.all.count > 1
            return [
                row("Manage Profiles", "Each local profile has its own library, history and Trakt connection.", active),
                row("Profile name", profiles.current.name, rename),
                row("New local profile", "Up to eight profiles. Addons and app preferences are shared.", create),
                row("Delete profile", "Erase the current profile on this Mac.", remove),
            ]
        case .shortcuts:
            let seek = number("Seek interval", "seekSeconds", [5, 10, 15, 30], options.seek, "s")
            let shortcuts = [
                ("Home · Discover · Library · Addons · Settings", "⌘1 – ⌘5"), ("Settings", "⌘,"),
                ("Search", "⌘F"), ("Back", "⌘["), ("Open file", "⌘O"), ("Open URL", "⌘L"),
                ("Play or pause", "Space"), ("Seek backward or forward", "←  →"), ("Full screen", "⌃⌘F"),
            ]
            return [
                row("Seek interval", "Arrow keys in the built-in player.", seek),
                heroCard(column(shortcuts.map { settingRow($0.0, "", control: chip($0.1, key: true)) })),
            ]
        case .updates:
            let status = wrapping(updateMessage())
            let check = ActionButton("Check now", symbol: "refresh-cw", primary: true) { [weak self] in
                self?.checkUpdates(status)
            }
            let open = ActionButton("Releases", symbol: "external-link") {
                NSWorkspace.shared.open(URL(string: "https://github.com/idsib/bloodio/releases")!)
            }
            return [
                row("Bloodio \(StableRelease.installed)", "Check GitHub for a stable macOS release.", check),
                status,
                row("Download an update", "Open the project’s release page in your browser.", open),
            ]
        }
    }

    private func nameProfile(create: Bool) {
        let dialog = NSAlert()
        dialog.messageText = create ? "Add profile" : "Rename profile"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 26))
        field.stringValue = create ? "" : profiles.current.name
        field.placeholderString = "Name"
        field.setAccessibilityLabel("Profile name")
        dialog.accessoryView = field
        dialog.window.initialFirstResponder = field
        dialog.addButton(withTitle: "Save")
        dialog.addButton(withTitle: "Cancel")
        dialog.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            if create {
                self.stopPlayback()
                self.resetCatalogs()
            }
            self.profileChange { try self.profiles.name(field.stringValue, create: create) }
        }
    }

    private func clearHistory() {
        let dialog = NSAlert()
        dialog.messageText = "Clear watch history for \(profiles.current.name)?"
        dialog.informativeText =
            "This stops playback and removes watch counts, resume positions and saved audio and subtitle choices. Bookmarks stay in your library."
        dialog.addButton(withTitle: "Cancel")
        dialog.addButton(withTitle: "Clear history").hasDestructiveAction = true
        dialog.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertSecondButtonReturn else { return }
            self.stopPlayback()
            self.profileChange { try self.profiles.clearHistory() }
        }
    }

    private func deleteProfile() {
        let dialog = NSAlert()
        dialog.messageText = "Delete \(profiles.current.name)?"
        dialog.informativeText =
            "This permanently removes the local library, history and Trakt connection for this profile."
        dialog.addButton(withTitle: "Cancel")
        dialog.addButton(withTitle: "Delete").hasDestructiveAction = true
        dialog.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .alertSecondButtonReturn else { return }
            self.stopPlayback()
            self.resetCatalogs()
            self.profileChange {
                if self.profiles.current.trakt {
                    try Trakt(client: self.client, profile: self.profiles.current.id).disconnect()
                }
                try self.profiles.deleteSelected()
            }
        }
    }

    private func updateMessage() -> String {
        guard let version = defaults.string(forKey: "latestStable"),
            let date = defaults.object(forKey: "lastUpdateCheck") as? Date
        else { return "No checks yet." }
        let result =
            version.compare(StableRelease.installed, options: .numeric) == .orderedDescending
            ? "Version \(version) is available." : "You’re up to date."
        return "\(result) Last checked \(date.formatted(date: .abbreviated, time: .shortened))."
    }

    private func checkUpdates(_ status: NSTextField) {
        operation?.cancel()
        status.stringValue = "Checking GitHub…"
        operation = Task { [weak self, client] in
            do {
                let version = try await StableRelease.latest(client)
                guard let self, !Task.isCancelled else { return }
                self.defaults.set(version, forKey: "latestStable")
                self.defaults.set(Date(), forKey: "lastUpdateCheck")
                status.stringValue = self.updateMessage()
            } catch {
                guard !Task.isCancelled else { return }
                status.stringValue = "Couldn’t check GitHub. Try again later."
            }
        }
    }
}
