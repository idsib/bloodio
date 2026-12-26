import Foundation

struct Cue: Decodable, Equatable {
    let start: Int
    let end: Int
    let text: String
}

enum Engine {
    static func redirect(from source: URL, to target: URL) -> Bool {
        var from = source.absoluteString
        var to = target.absoluteString
        let allowed = from.withUTF8 { a in
            to.withUTF8 { b in bloodio_redirect(a.baseAddress, a.count, b.baseAddress, b.count) }
        }
        return blood_last_trap_code() == 0 && allowed
    }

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

    static func manifest(_ source: Data) -> Addon.Manifest? {
        guard source.count <= 524288 else { return nil }
        return decode(source, using: bloodio_manifest)
    }

    static func catalog(_ source: Data, skip: Int = 0) -> CatalogResult? {
        guard source.count <= 6_291_456, skip >= 0 else { return nil }
        return decode(source) { bloodio_catalog($0, $1, UInt64(skip), $2, $3) }
    }

    static func captions(_ source: Data) -> [Cue] {
        guard source.count <= 2_097_152 else { return [] }
        let cues: [Cue]? = decode(source, using: bloodio_captions)
        return cues?.sorted { $0.start < $1.start } ?? []
    }

    private static func decode<T: Decodable>(
        _ source: Data, using transform: (UnsafePointer<UInt8>?, Int, UnsafeMutablePointer<UInt8>?, Int) -> UInt64
    ) -> T? {
        guard !source.isEmpty else { return nil }
        var buffer = Data(count: max(256, source.count))
        for _ in 0..<2 {
            let size = source.withUnsafeBytes { bytes in
                buffer.withUnsafeMutableBytes { out in
                    transform(
                        bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count,
                        out.bindMemory(to: UInt8.self).baseAddress, out.count)
                }
            }
            guard blood_last_trap_code() == 0, size > 0, size <= 8_388_608 else { return nil }
            if size > buffer.count {
                buffer.count = Int(size)
                continue
            }
            buffer.count = Int(size)
            return try? JSONDecoder().decode(T.self, from: buffer)
        }
        return nil
    }
}
