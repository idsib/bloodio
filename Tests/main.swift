import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    Task { @MainActor in
        do {
            if let clip = ProcessInfo.processInfo.environment["BLOODIO_BENCHMARK_CLIP"] {
                let url = URL(fileURLWithPath: clip)
                if CommandLine.arguments.contains("--write-clip") {
                    try await MediaFixture.write(to: url, seconds: 10, width: 1920)
                    exit(0)
                }
                if CommandLine.arguments.contains("--benchmark") {
                    try await measureWorkload(clip: url)
                    exit(0)
                }
            }
            testEngine()
            try testFeeds()
            try await testCollection()
            try await testClient()
            try await testPlayback()
            try await testWindows()
            try await testScreens()
            try await testSubtitles()
            try await testResume()
            try await testStreaming()
            if CommandLine.arguments.contains("--live") {
                try await testPublicAddons()
                try await testCinemetaWindow()
            }
            print("All native tests passed")
            exit(0)
        } catch let failure as MediaFixture.Failure {
            print("Media fixture failed: \(failure)")
            exit(1)
        } catch {
            print(
                "Test failed: \((error as? ClientError)?.localizedDescription ?? String(describing: type(of: error)))")
            exit(1)
        }
    }
    app.run()
    exit(1)
}
