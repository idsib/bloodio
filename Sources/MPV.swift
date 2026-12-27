import AppKit

enum MPV {
    static let preference = "useMPV"

    @MainActor static func detect() -> URL? {
        let files = FileManager.default
        let bundles = [
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: "io.mpv"),
            URL(fileURLWithPath: "/Applications/mpv.app"),
            files.homeDirectoryForCurrentUser.appendingPathComponent("Applications/mpv.app"),
        ]
        for case let url? in bundles {
            guard let bundle = Bundle(url: url), bundle.bundleIdentifier == "io.mpv",
                let binary = bundle.executableURL, binary.lastPathComponent == "mpv",
                files.isExecutableFile(atPath: binary.path)
            else { continue }
            return binary
        }
        for path in ["/opt/homebrew/bin/mpv", "/usr/local/bin/mpv", "/opt/local/bin/mpv"] {
            let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
            if files.isExecutableFile(atPath: url.path),
                (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
            {
                return url
            }
        }
        return nil
    }

    static func command(_ url: URL, executable: URL, start: Int = 0) throws -> Process {
        guard let entry = Engine.playlist(url) else { throw ClientError.url }
        let input = Pipe()
        let writer = input.fileHandleForWriting
        // Fill a bounded pipe before launch. A full pipe must never block the UI.
        guard fcntl(writer.fileDescriptor, F_SETFL, O_NONBLOCK) == 0 else { throw ClientError.unavailable }
        try writer.write(contentsOf: entry)
        try writer.close()
        let process = Process()
        process.executableURL = executable
        process.arguments = [
            "--no-config", "--load-scripts=no", "--ytdl=no", "--no-terminal", "--no-input-terminal",
            "--no-save-position-on-quit", "--no-resume-playback", "--load-unsafe-playlists=no",
            "--autoload-files=no", "--hwdec=videotoolbox", "--tls-verify=yes", "--playlist=-",
        ]
        if start > 0 { process.arguments?.insert("--start=\(start)", at: 0) }
        process.standardInput = input
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return process
    }
}
