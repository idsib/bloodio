import AppKit

extension Browser {
    func traktRows() -> [NSView] {
        let service = Trakt(client: client, profile: profiles.current.id)
        let status = wrapping("")
        status.isSelectable = true
        if profiles.current.trakt {
            let disconnect = ActionButton("Disconnect", style: Hero.current.remove) { [weak self] in
                guard let self else { return }
                self.operation?.cancel()
                do {
                    try service.disconnect()
                    try self.profiles.edit { $0.trakt = false }
                    self.go(.settings)
                } catch { status.stringValue = "Couldn’t remove the connection from Keychain." }
            }
            let transfer = ActionButton("Import", symbol: "download", primary: true) { [weak self] in
                guard let self else { return }
                self.operation?.cancel()
                status.stringValue = "Reading your Trakt watchlist…"
                self.operation = Task { [weak self] in
                    do {
                        let list = try await service.watchlist(service.session())
                        guard let self, !Task.isCancelled, self.profiles.current.id == service.profile else { return }
                        let count = try self.profiles.importWatchlist(list)
                        status.stringValue = "Added \(count) new bookmarks to your library."
                    } catch {
                        guard !Task.isCancelled else { return }
                        status.stringValue =
                            (error as? Profiles.Failure)?.errorDescription
                            ?? "Couldn’t import the watchlist. Retry or reconnect Trakt."
                    }
                }
            }
            return [
                heroCard(
                    settingRow(
                        "Trakt", "Connected for \(profiles.current.name). Disconnect removes the local credentials.",
                        control: disconnect)),
                heroCard(
                    settingRow(
                        "Import watchlist",
                        "Add up to 100 recent movies and 100 shows with IMDb IDs. Your watch history stays on this Mac.",
                        control: transfer)),
                status,
            ]
        }
        let appID = NSTextField()
        appID.placeholderString = "Trakt client ID"
        appID.setAccessibilityLabel("Trakt client ID")
        appID.controlSize = .large
        appID.lineBreakMode = .byTruncatingMiddle
        appID.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let register = ActionButton("Register app", symbol: "external-link") {
            NSWorkspace.shared.open(URL(string: "https://app.trakt.tv/settings/apps/api/new")!)
        }
        let actions = stack([], horizontal: true, gap: 8)
        let connect = ActionButton("Connect", symbol: "link", primary: true) { [weak self, weak actions] in
            guard let self, let actions else { return }
            let clientID = appID.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clientID.isEmpty else {
                status.stringValue = "Enter the client ID from your registered app."
                return
            }
            status.stringValue = "Requesting an activation code…"
            self.operation?.cancel()
            self.operation = Task { [weak self, weak actions] in
                do {
                    let code = try await service.begin(clientID)
                    guard let actions, !Task.isCancelled, let url = URL(string: code.verificationUrl) else { return }
                    for view in actions.arrangedSubviews { view.removeFromSuperview() }
                    actions.addArrangedSubview(
                        ActionButton("Open Trakt", symbol: "external-link", primary: true) {
                            NSWorkspace.shared.open(url)
                        })
                    actions.addArrangedSubview(ActionButton("Cancel") { [weak self] in self?.go(.settings) })
                    status.stringValue =
                        "Enter \(code.userCode) at \(code.verificationUrl) and approve this app. Keep this page open."
                    let session = try await service.connect(clientID, device: code)
                    guard let self, !Task.isCancelled, self.profiles.current.id == service.profile else { return }
                    try service.store(session)
                    try self.profiles.edit { $0.trakt = true }
                    self.go(.settings)
                } catch {
                    guard !Task.isCancelled else { return }
                    self?.go(.settings)
                    if let window = self?.window {
                        alert(
                            window, title: "Couldn’t connect to Trakt",
                            detail: "Check your client ID, authorization and Keychain access, then try again.")
                    }
                }
            }
        }
        actions.addArrangedSubview(connect)
        actions.addArrangedSubview(register)
        return [
            heroCard(
                column(
                    [
                        label("Trakt", 16, weight: .semibold),
                        wrapping(
                            "Register a Trakt API app, then enter its client ID to authorize watchlist imports for this profile. Bloodio stores authorization in Keychain."
                        ),
                        appID, actions, status,
                    ], gap: 14))
        ]
    }
}
