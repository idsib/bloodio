import Foundation

struct Cue: Decodable, Equatable {
    let start: Int
    let end: Int
    let text: String
}

enum Engine {
    static func route(
        _ manifest: Data, resource: String, type: String, id: String,
        extras: [String: String] = [:]
    ) -> String? {
        var fields = extras
        fields["resource"] = resource
        fields["type"] = type
        fields["id"] = id
        guard let query = try? JSONEncoder().encode(fields) else { return nil }
        var output = [UInt8](repeating: 0, count: 8192)
        let length = manifest.withUnsafeBytes { bytes in
            query.withUnsafeBytes { q in
                output.withUnsafeMutableBufferPointer { out in
                    bloodio_path(
                        bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count,
                        q.bindMemory(to: UInt8.self).baseAddress, q.count,
                        out.baseAddress, out.count)
                }
            }
        }
        guard blood_last_trap_code() == 0, length > 0, length <= output.count else { return nil }
        return String(bytes: output.prefix(Int(length)), encoding: .utf8)
    }

    static func captions(_ source: Data) -> [Cue] {
        guard (1...2_097_152).contains(source.count) else { return [] }
        var buffer = Data(count: max(256, source.count * 2))
        for _ in 0..<2 {
            let size = source.withUnsafeBytes { bytes in
                buffer.withUnsafeMutableBytes { out in
                    bloodio_captions(
                        bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count,
                        out.bindMemory(to: UInt8.self).baseAddress, out.count)
                }
            }
            guard blood_last_trap_code() == 0, size > 0, size <= 8_388_608 else { return [] }
            if size > buffer.count {
                buffer.count = Int(size)
                continue
            }
            buffer.count = Int(size)
            return (try? JSONDecoder().decode([Cue].self, from: buffer))?.sorted { $0.start < $1.start } ?? []
        }
        return []
    }
}
