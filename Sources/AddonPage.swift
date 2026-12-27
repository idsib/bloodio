import AppKit

extension Browser {
    private func loading(_ text: String) {
        operation?.cancel()
        let spinner = NSProgressIndicator()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.startAnimation(nil)
        let view = NSView()
        let cancel = ActionButton("Cancel") { [weak self] in self?.go(.addons) }
        let group = stack([stack([spinner, label(text)], horizontal: true), cancel], gap: 20)
        group.alignment = .centerX
        view.center(group)
        replace(view)
    }

    func restore(then page: Destination) {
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
            self.resetCatalogs()
            self.go(loaded.isEmpty && !records.isEmpty && page != .library ? .addons : page)
        }
    }

    func install(_ link: String, replacing old: Installation? = nil) {
        guard let address = try? Address.manifest(link), old == nil || old?.host == address.host else {
            alert(
                window, title: "Check the addon link",
                detail: "Use the provider’s full https:// or stremio:// link ending in /manifest.json.")
            return
        }
        guard old != nil || installed.count < 16,
            !installed.contains(where: {
                $0.key != old?.key && ($0.key == address.absoluteString || providers[$0.key]?.url == address)
            })
        else {
            alert(
                window, title: "Unable to add this provider",
                detail: "Check for an existing installation or remove an addon. Bloodio supports 16 installations.")
            return
        }
        loading("Checking \(address.host ?? "provider")…")
        operation = Task { [weak self, client] in
            do {
                let addon = try await client.load(address)
                guard let self, !Task.isCancelled else { return }
                if let old, let existing = self.providers[old.key], existing.id != addon.id {
                    throw ClientError.manifest
                }
                let record = try Installation.install(addon, in: self.defaults, replacing: old)
                if let old { self.providers.removeValue(forKey: old.key) }
                self.installed = Installation.saved(in: self.defaults)
                self.providers[record.key] = addon
                self.resetCatalogs()
                self.go(old == nil && !addon.catalogs.isEmpty ? .discover : .addons)
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.go(.addons)
                alert(self.window, title: "Couldn’t save provider", detail: ClientError.message(error))
            }
        }
    }

    private func remove(_ record: Installation) {
        do {
            try record.remove(from: defaults)
            providers.removeValue(forKey: record.key)
            installed.removeAll { $0.key == record.key }
            resetCatalogs()
            go(.addons)
        } catch { alert(window, title: "Couldn’t remove provider", detail: ClientError.message(error)) }
    }

    func addonPage() {
        let reload = ActionButton("Reload", symbol: "refresh-cw", style: Hero.current.ghost) { [weak self] in
            self?.restore(then: .discover)
        }
        reload.isEnabled = !installed.isEmpty
        let add = ActionButton("Add addon…", symbol: "plus", primary: true) { [weak self] in self?.prompt(addon: true) }
        let header = stack([heading("Addons"), NSView(), reload, add], horizontal: true)
        let note = wrapping("Install providers you trust. They can see your IP address, searches and requested titles.")
        var rows: [NSView] = [heading("Installed", section: true)]
        if installed.isEmpty { rows.append(label("No addons installed.", secondary: true)) }
        for item in installed {
            let info = providers[item.key] == nil ? "\(item.host)    ·    Unavailable" : item.host
            let configure = ActionButton("Configure", symbol: "settings-2") { [weak self] in
                self?.prompt(addon: true, replacing: item)
            }
            let delete = ActionButton("Remove", style: Hero.current.remove) { [weak self] in self?.remove(item) }
            configure.setAccessibilityLabel("Configure \(item.name)")
            delete.setAccessibilityLabel("Remove \(item.name)")
            rows.append(
                heroCard(settingRow(item.name, info, control: stack([configure, delete], horizontal: true, gap: 8))))
        }
        rows.append(heading("Discover", section: true))
        for (link, name, summary) in [
            (Addon.cinemeta, "Cinemeta", "Movie and series catalogs, anime, search and metadata"),
            (Addon.kitsu, "Anime Kitsu", "Community anime catalogs, search and episode details"),
            (Addon.openSubtitles, "OpenSubtitles", "Subtitles for supported IMDb titles"),
        ] {
            let install = ActionButton("Install", symbol: "plus") { [weak self] in self?.install(link) }
            install.setAccessibilityLabel("Install \(name)")
            let installed = self.installed.contains { $0.key == link }
            rows.append(heroCard(settingRow(name, summary, control: installed ? chip("Installed") : install)))
        }
        replace(column([header, note, scrolling(column(rows))], gap: 18))
    }
}
