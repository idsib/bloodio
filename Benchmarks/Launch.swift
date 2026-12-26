import AppKit

// Keep paths, window titles, arguments and provider data out of the samples.
struct Sample: Codable {
    let elapsedMS: Double
    let processes: Int
    let footprintBytes: UInt64
    let residentBytes: UInt64
    let cpuMS: Double
    let idleWakeups: UInt64
    let diskReadBytes: UInt64
    let diskWriteBytes: UInt64
    let energyNJ: UInt64?
    let newWebKitProcesses: Int
    let newWebKitFootprintBytes: UInt64
}

struct Trial: Codable {
    let name: String
    let version: String
    let bundleBytes: Int
    let pair: Int
    let firstWindowMS: Double
    let samples: [Sample]
}

enum Failure: Error { case app, running, launch, sample, timeout }

func usage(_ pid: pid_t) -> rusage_info_v6? {
    var info = rusage_info_v6()
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
            proc_pid_rusage(pid, RUSAGE_INFO_V6, $0)
        }
    }
    return result == 0 ? info : nil
}

func descendants(_ pid: pid_t) throws -> Set<pid_t> {
    var found = Set([pid])
    var pending = [pid]
    while let parent = pending.popLast() {
        var children = [pid_t](repeating: 0, count: 256)
        let count = proc_listchildpids(parent, &children, Int32(children.count * MemoryLayout<pid_t>.stride))
        guard count >= 0, count < children.count else { throw Failure.sample }
        for child in children.prefix(Int(count)) where found.insert(child).inserted {
            pending.append(child)
        }
    }
    return found
}

// XPC helpers can be parented by launchd. Report new WebKit services separately;
// concurrent apps could also have started them.
func webKitProcesses() throws -> Set<pid_t> {
    var pids = [pid_t](repeating: 0, count: 4096)
    let capacity = Int32(pids.count * MemoryLayout<pid_t>.stride)
    let bytes = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &pids, capacity)
    guard bytes > 0, bytes < capacity else { throw Failure.sample }
    var path = [CChar](repeating: 0, count: 4096)
    return Set(
        pids.prefix(Int(bytes) / MemoryLayout<pid_t>.stride).filter { pid in
            proc_pidpath(pid, &path, UInt32(path.count)) > 0 && String(cString: path).contains("/com.apple.WebKit.")
        })
}

func visible(_ pid: pid_t) -> Bool {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    return (windows as? [[String: Any]] ?? []).contains { row in
        guard row[kCGWindowOwnerPID as String] as? pid_t == pid,
            row[kCGWindowLayer as String] as? Int == 0,
            let frame = row[kCGWindowBounds as String] as? [String: Double]
        else { return false }
        return frame["Width", default: 0] >= 300 && frame["Height", default: 0] >= 160
    }
}

func sample(_ pid: pid_t, start: Double, baseline: Set<pid_t>) throws -> Sample {
    let group = try descendants(pid)
    let values = group.compactMap(usage)
    guard values.count == group.count else { throw Failure.sample }
    let elapsed = (CACurrentMediaTime() - start) * 1000
    let helpers = try webKitProcesses().subtracting(baseline).subtracting(group).compactMap(usage)
    func sum(_ key: KeyPath<rusage_info_v6, UInt64>) -> UInt64 {
        values.reduce(0) { $0 + $1[keyPath: key] }
    }
    var scale = mach_timebase_info_data_t()
    mach_timebase_info(&scale)
    let cpu = Double(sum(\.ri_user_time) + sum(\.ri_system_time)) * Double(scale.numer) / Double(scale.denom)
    let energy = sum(\.ri_energy_nj)
    return Sample(
        elapsedMS: elapsed, processes: group.count,
        footprintBytes: sum(\.ri_phys_footprint), residentBytes: sum(\.ri_resident_size),
        cpuMS: cpu / 1e6, idleWakeups: sum(\.ri_pkg_idle_wkups),
        diskReadBytes: sum(\.ri_diskio_bytesread), diskWriteBytes: sum(\.ri_diskio_byteswritten),
        energyNJ: energy > 0 ? energy : nil,
        newWebKitProcesses: helpers.count, newWebKitFootprintBytes: helpers.reduce(0) { $0 + $1.ri_phys_footprint })
}

func size(_ path: URL) throws -> Int {
    let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
    guard let files = FileManager.default.enumerator(at: path, includingPropertiesForKeys: keys) else {
        throw Failure.app
    }
    var bytes = 0
    for case let file as URL in files {
        let attr = try file.resourceValues(forKeys: Set(keys))
        if attr.isRegularFile == true { bytes += attr.fileSize ?? 0 }
    }
    return bytes
}

func trial(_ path: String, pair: Int) throws -> Trial {
    guard let bundle = Bundle(path: path), let executable = bundle.executableURL,
        let id = bundle.bundleIdentifier,
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    else { throw Failure.app }
    guard NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty else { throw Failure.running }
    let manager = FileManager.default
    // Keep the home short enough for Unix socket paths.
    let home = URL(fileURLWithPath: "/tmp").appendingPathComponent("bloodio-bench-\(UUID().uuidString.prefix(8))")
    try manager.createDirectory(at: home, withIntermediateDirectories: false)
    defer { try? manager.removeItem(at: home) }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
    process.arguments = [
        "-D", "REAL_HOME=\(manager.homeDirectoryForCurrentUser.path)", "-D", "APP=\(bundle.bundleURL.path)",
        "-D", "BUNDLE_ID=\(id)", "-p",
        """
        (version 1)(allow default)
        (deny file-read-data (require-all (subpath (param "REAL_HOME")) (require-not (subpath (param "APP")))))
        (deny file-write* (subpath (param "REAL_HOME")))
        (deny user-preference-write)
        (deny user-preference-read (preference-domain (param "BUNDLE_ID")))
        """, executable.path,
    ]
    process.environment = [
        "HOME": home.path, "CFFIXED_USER_HOME": home.path, "TMPDIR": home.path,
        "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
    ]
    process.currentDirectoryURL = home
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    let baseline = try webKitProcesses()
    let start = CACurrentMediaTime()
    try process.run()
    let pid = process.processIdentifier
    defer {
        if process.isRunning { process.terminate() }
        process.waitUntilExit()
    }
    while !visible(pid) {
        guard process.isRunning else { throw Failure.launch }
        guard CACurrentMediaTime() - start < 25 else { throw Failure.timeout }
        Thread.sleep(forTimeInterval: 0.01)
    }
    let shown = CACurrentMediaTime()
    var samples = [Sample]()
    for offset in [0.0, 1, 2, 5, 10] {
        Thread.sleep(forTimeInterval: max(0, shown + offset - CACurrentMediaTime()))
        guard process.isRunning else { throw Failure.launch }
        samples.append(try sample(pid, start: start, baseline: baseline))
    }
    return try Trial(
        name: executable.lastPathComponent, version: version, bundleBytes: size(bundle.bundleURL),
        pair: pair, firstWindowMS: (shown - start) * 1000, samples: samples)
}

let apps = Array(CommandLine.arguments.dropFirst())
guard !apps.isEmpty else { exit(64) }
let encoder = JSONEncoder()
encoder.outputFormatting = .sortedKeys
do {
    for pair in 0...6 {
        for app in pair.isMultiple(of: 2) ? apps : apps.reversed() {
            var line = try encoder.encode(trial(app, pair: pair))
            line.append(10)
            FileHandle.standardOutput.write(line)
        }
    }
} catch {
    FileHandle.standardError.write(Data("Launch measurement failed: \(error as? Failure ?? .app)\n".utf8))
    exit(1)
}
