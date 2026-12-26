import Foundation

/// One ephemeral connection pool. A task owns its receiver until completion;
/// URLSession calls delegates on its serial queue.
final class Client: @unchecked Sendable {
    static let shared = Client()
    private let session: URLSession

    init(configuration: URLSessionConfiguration = .ephemeral) {
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 25
        configuration.httpMaximumConnectionsPerHost = 4
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        session = URLSession(configuration: configuration)
    }

    private final class Receiver: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        let limit: Int
        let continuation: CheckedContinuation<Data, Error>
        var data = Data()
        var failure: ClientError?

        init(_ limit: Int, _ continuation: CheckedContinuation<Data, Error>) {
            self.limit = limit
            self.continuation = continuation
        }

        func urlSession(
            _ session: URLSession, task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            guard let url = request.url, Address.publicURL(url.absoluteString) != nil,
                url.host == task.originalRequest?.url?.host, url.port == task.originalRequest?.url?.port
            else {
                failure = .url
                completionHandler(nil)
                return
            }
            completionHandler(request)
        }

        func urlSession(
            _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
            completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
        ) {
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                failure = failure ?? .status(http.statusCode)
            } else if response.expectedContentLength > Int64(limit) {
                failure = .limit
            }
            completionHandler(failure == nil ? .allow : .cancel)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
            guard chunk.count <= limit - data.count else {
                failure = .limit
                dataTask.cancel()
                return
            }
            data.append(chunk)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            if let failure {
                continuation.resume(throwing: failure)
            } else if error != nil {
                continuation.resume(throwing: ClientError.unavailable)
            } else {
                continuation.resume(returning: data)
            }
        }
    }

    func fetch(_ url: URL, limit: Int) async throws -> Data {
        try Task.checkCancellation()
        guard Address.publicURL(url.absoluteString) != nil else { throw ClientError.url }
        let task = session.dataTask(with: url)
        let data = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                task.delegate = Receiver(limit, continuation)
                task.resume()
            }
        } onCancel: {
            task.cancel()
        }
        try Task.checkCancellation()
        return data
    }

    func load(_ url: URL) async throws -> Addon {
        let address = try Address.manifest(url.absoluteString)
        return try await Addon(url: address, data: fetch(address, limit: 524288))
    }

    func request<T: Decodable>(_ type: T.Type, at url: URL) async throws -> T {
        let body = try await fetch(url, limit: 6_291_456)
        do { return try JSONDecoder().decode(type, from: body) } catch { throw ClientError.response }
    }
}

struct Library {
    let addons: [Addon]
    var client = Client.shared

    func search(_ text: String) async throws -> [Media] {
        let urls = addons.flatMap { addon in
            addon.catalogs.compactMap { catalog in
                addon.endpoint("catalog", catalog.type, catalog.id, extras: ["search": text])
            }
        }
        var seen = Set<String>()
        let pages = try await all(CatalogResult.self, urls: urls)
        return pages.flatMap(\.items).filter { seen.insert($0.type + "\0" + $0.id).inserted }
    }

    func details(_ item: Media, provider: Addon?) async throws -> Media {
        let ordered = [provider].compactMap { $0 } + addons.filter { $0.url != provider?.url }
        let urls = ordered.compactMap { $0.endpoint("meta", item.type, item.id) }
        for url in urls {
            try Task.checkCancellation()
            if let result = try? await client.request(MetaResult.self, at: url),
                result.meta.id == item.id, result.meta.type == item.type
            {
                return result.meta
            }
        }
        if !urls.isEmpty { throw ClientError.unavailable }
        return item
    }

    func streams(type: String, id: String) async throws -> [Stream] {
        let urls = addons.compactMap { $0.endpoint("stream", type, id) }
        let results = try await all(StreamResult.self, urls: urls)
        return results.flatMap(\.streams).compactMap(\.value)
    }

    func subtitles(type: String, id: String, hints: [String: String]) async throws -> [Subtitle] {
        let urls = addons.compactMap { $0.endpoint("subtitles", type, id, extras: hints) }
        let results = try await all(SubtitleResult.self, urls: urls)
        return results.flatMap(\.subtitles).compactMap(\.value)
    }

    // Keep installation order even if the second provider finishes first.
    private func all<T: Decodable & Sendable>(_ type: T.Type, urls: [URL]) async throws -> [T] {
        guard !urls.isEmpty else { throw ClientError.unsupported }
        return try await withThrowingTaskGroup(of: (Int, T?).self) { group in
            for (i, url) in urls.prefix(24).enumerated() {
                group.addTask { (i, try? await client.request(type, at: url)) }
            }
            var results = [(Int, T)]()
            for try await (index, value) in group {
                if let value { results.append((index, value)) }
            }
            try Task.checkCancellation()
            guard !results.isEmpty else { throw ClientError.unavailable }
            return results.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }
}
