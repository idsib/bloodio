import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let browser = Browser()

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMenus()
        let smoke = CommandLine.arguments.contains("--smoke-test")
        browser.start(fresh: smoke)
        if smoke {
            DispatchQueue.main.async { [browser] in
                browser.window.displayIfNeeded()
                let manifest = Data(#"{"resources":["stream"],"types":["movie"]}"#.utf8)
                guard browser.window.isVisible, NSImage(named: "logo") != nil,
                    Engine.route(manifest, resource: "stream", type: "movie", id: "sample")
                        == "stream/movie/sample.json"
                else { exit(1) }
                print("Bloodio: window, artwork and Blood core loaded")
                NSApp.terminate(nil)
            }
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { browser.stopPlayback() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { browser.window.makeKeyAndOrderFront(nil) }
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first, url.isFileURL else { return }
        browser.play(url, url.lastPathComponent)
    }

    private func configureMenus() {
        let bar = NSMenu()
        func menu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            item.submenu = menu
            bar.addItem(item)
            return menu
        }
        let app = menu("Bloodio")
        app.addItem(
            withTitle: "About Bloodio", action: #selector(NSApp.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Settings…", action: #selector(Browser.showSettings), keyEquivalent: ",").target =
            browser
        app.addItem(withTitle: "Default Player…", action: #selector(Browser.playerSettings), keyEquivalent: "").target =
            browser
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Bloodio", action: #selector(NSApp.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Bloodio", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        let file = menu("File")
        file.addItem(withTitle: "Open File…", action: #selector(Browser.openFile), keyEquivalent: "o").target = browser
        file.addItem(withTitle: "Open URL…", action: #selector(Browser.openURL), keyEquivalent: "l").target = browser
        file.addItem(.separator())
        file.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let edit = menu("Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Search", action: #selector(Browser.focusSearch), keyEquivalent: "f").target = browser
        let view = menu("View")
        for page in Destination.allCases {
            let item = view.addItem(
                withTitle: page.title, action: #selector(Browser.navigate(_:)), keyEquivalent: String(page.rawValue + 1)
            )
            item.tag = page.rawValue
            item.target = browser
        }
        let window = menu("Window")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        window.addItem(
            withTitle: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"
        )
        .keyEquivalentModifierMask = [.command, .control]
        window.addItem(withTitle: "Back", action: #selector(back), keyEquivalent: "[").target = self
        NSApp.windowsMenu = window
        NSApp.mainMenu = bar
    }

    @objc private func back() { browser.back() }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
