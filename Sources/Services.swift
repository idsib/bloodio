import Foundation
import Security

private func decodeResponse<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return try decoder.decode(type, from: data)
}

struct StableRelease: Decodable {
    let tagName: String
    let draft: Bool
    let prerelease: Bool

    static var installed: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.2.0"
    }

    static func latest(_ client: Client) async throws -> String {
        let url = URL(string: "https://api.github.com/repos/idsib/bloodio/releases/latest")!
        var request = URLRequest(url: url)
        request.setValue("Bloodio/\(installed)", forHTTPHeaderField: "User-Agent")
        let data = try await client.send(request, limit: 524288)
        let release = try decodeResponse(Self.self, from: data)
        guard !release.draft, !release.prerelease,
            release.tagName.range(of: #"\Av[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}\z"#, options: .regularExpression) != nil
        else { throw ClientError.response }
        return String(release.tagName.dropFirst())
    }
}

struct Trakt {
    struct Device: Decodable {
        let userCode: String
        let deviceCode: String
        let verificationUrl: String
        let expiresIn: Int
        let interval: Int
    }

    struct Session: Codable {
        let clientID: String
        let access: String
        let refresh: String
        let expires: Date
    }

    private struct Grant: Decodable {
        let accessToken: String
        let refreshToken: String
        let expiresIn: Int
    }

    private struct ListEntry: Decodable {
        struct Title: Decodable {
            struct IDs: Decodable { let imdb: String? }
            let title: String
            let year: Int?
            let ids: IDs
        }
        let movie: Title?
        let show: Title?

        var media: Media? {
            guard let item = movie ?? show, !item.title.isEmpty,
                let id = item.ids.imdb, id.range(of: #"\Att[0-9]{1,14}\z"#, options: .regularExpression) != nil
            else { return nil }
            return Media(
                id: id, type: movie == nil ? "series" : "movie", name: item.title,
                poster: "https://images.metahub.space/poster/small/\(id)/img", description: nil,
                releaseInfo: item.year.map(String.init), runtime: nil, genres: nil, imdbRating: nil, videos: nil,
                behaviorHints: nil)
        }
    }

    let client: Client
    let profile: String

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "io.github.idsib.bloodio.trakt",
            kSecAttrAccount as String: profile,
        ]
    }

    func store(_ session: Session) throws {
        let data = try JSONEncoder().encode(session)
        let values = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw ClientError.storage }
        } else if status != errSecSuccess {
            throw ClientError.storage
        }
    }

    func disconnect() throws {
        let result = SecItemDelete(query as CFDictionary)
        guard result == errSecSuccess || result == errSecItemNotFound else { throw ClientError.storage }
    }

    func session() async throws -> Session {
        var item = query
        item[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let bytes = result as? Data,
            let current = try? JSONDecoder().decode(Session.self, from: bytes)
        else { throw ClientError.storage }
        if current.expires.timeIntervalSinceNow > 60 { return current }
        let next = try await grant(
            current.clientID, route: "token",
            fields: [
                "refresh_token": current.refresh, "grant_type": "refresh_token",
                "redirect_uri": "urn:ietf:wg:oauth:2.0:oob",
            ])
        try Task.checkCancellation()
        try store(next)
        return next
    }

    private func authorize(_ clientID: String, route: String, fields: [String: String]) async throws -> Data {
        guard clientID.range(of: #"\A[a-zA-Z0-9_-]{8,128}\z"#, options: .regularExpression) != nil else {
            throw ClientError.response
        }
        var request = URLRequest(url: URL(string: "https://auth.trakt.tv/oauth/\(route)")!)
        var body = fields
        body["client_id"] = clientID
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2", forHTTPHeaderField: "trakt-api-version")
        request.setValue(clientID, forHTTPHeaderField: "trakt-api-key")
        return try await client.send(request, limit: 32768)
    }

    func begin(_ clientID: String) async throws -> Device {
        let data = try await authorize(clientID, route: "device/code", fields: [:])
        let code = try decodeResponse(Device.self, from: data)
        guard ["https://auth.trakt.tv/activate", "https://trakt.tv/activate"].contains(code.verificationUrl),
            (1...60).contains(code.interval), (1...1800).contains(code.expiresIn),
            (1...512).contains(code.deviceCode.count),
            code.userCode.range(of: #"\A[a-zA-Z0-9-]{4,24}\z"#, options: .regularExpression) != nil
        else { throw ClientError.response }
        return code
    }

    private func grant(_ clientID: String, route: String, fields: [String: String]) async throws -> Session {
        let data = try await authorize(clientID, route: route, fields: fields)
        let token = try decodeResponse(Grant.self, from: data)
        guard (1...31_536_000).contains(token.expiresIn), !token.refreshToken.isEmpty,
            !token.accessToken.isEmpty, token.accessToken.utf8.allSatisfy({ (33...126).contains($0) })
        else { throw ClientError.response }
        return Session(
            clientID: clientID, access: token.accessToken, refresh: token.refreshToken,
            expires: Date().addingTimeInterval(TimeInterval(token.expiresIn)))
    }

    func connect(_ clientID: String, device: Device) async throws -> Session {
        let expiry = Date().addingTimeInterval(TimeInterval(device.expiresIn))
        var interval = device.interval
        while expiry.timeIntervalSinceNow > Double(interval) {
            try await Task.sleep(for: .seconds(interval))
            guard Date() < expiry else { break }
            do {
                return try await grant(clientID, route: "device/token", fields: ["code": device.deviceCode])
            } catch ClientError.status(400) { continue } catch ClientError.status(429) { interval += 5 }
        }
        throw ClientError.status(410)
    }

    func watchlist(_ session: Session) async throws -> [Media] {
        var items = [Media]()
        for kind in ["movies", "shows"] {
            let url = URL(string: "https://api.trakt.tv/sync/watchlist/\(kind)/added/desc?limit=100")!
            var request = URLRequest(url: url)
            request.setValue("Bearer \(session.access)", forHTTPHeaderField: "Authorization")
            request.setValue("2", forHTTPHeaderField: "trakt-api-version")
            request.setValue(session.clientID, forHTTPHeaderField: "trakt-api-key")
            let data = try await client.send(request, limit: 2_097_152)
            let list = try JSONDecoder().decode([Entry<ListEntry>].self, from: data)
            items += list.prefix(100).compactMap { $0.value?.media }
        }
        return items
    }
}
