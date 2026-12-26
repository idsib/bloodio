import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    Task { @MainActor in
        do {
            testEngine()
            try await testClient()
            try await testPlayback()
            try await testWindows()
            if CommandLine.arguments.contains("--live") { try await testPublicAddons() }
            print("All native tests passed")
            exit(0)
        } catch {
            print("Test failed: \(type(of: error))")
            exit(1)
        }
    }
    app.run()
    exit(1)
}
