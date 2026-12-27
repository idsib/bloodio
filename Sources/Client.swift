import Foundation
import os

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
        let redirects: Bool
        let continuation: CheckedContinuation<(Data, HTTPURLResponse), Error>
        var data = Data()
        var failure: ClientError?

        init(_ limit: Int, redirects: Bool, _ continuation: CheckedContinuation<(Data, HTTPURLResponse), Error>) {
            self.limit = limit
            self.redirects = redirects
            self.continuation = continuation
        }

        func urlSession(
            _ session: URLSession, task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            guard redirects, let source = task.originalRequest?.url, let url = request.url,
                Address.allowsRedirect(from: source, to: url)
            else {
                failure = .redirect
                completionHandler(nil)
                return
            }
            var next = request
            if task.originalRequest?.httpMethod == "HEAD" { next.httpMethod = "HEAD" }
            if let range = task.originalRequest?.value(forHTTPHeaderField: "Range") {
                next.setValue(range, forHTTPHeaderField: "Range")
            }
            completionHandler(next)
        }

        func urlSession(
            _ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
            completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
        ) {
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                failure = failure ?? .status(http.statusCode)
            } else if dataTask.originalRequest?.httpMethod != "HEAD", response.expectedContentLength > Int64(limit) {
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
            } else if let response = task.response as? HTTPURLResponse {
                continuation.resume(returning: (data, response))
            } else {
                continuation.resume(throwing: ClientError.response)
            }
        }
    }

    func fetch(_ url: URL, limit: Int) async throws -> Data {
        try await send(URLRequest(url: url), limit: limit, redirects: true)
    }

    func send(_ request: URLRequest, limit: Int, redirects: Bool = false) async throws -> Data {
        try await response(request, limit: limit, redirects: redirects).0
    }

    func response(_ request: URLRequest, limit: Int, redirects: Bool, timeout: Duration? = nil) async throws -> (
        Data, HTTPURLResponse
    ) {
        try Task.checkCancellation()
        guard let url = request.url, Address.publicURL(url.absoluteString) != nil else { throw ClientError.url }
        let active = OSAllocatedUnfairLock<URLSessionDataTask?>(initialState: nil)
        var timer: Task<Void, Error>?
        defer { timer?.cancel() }
        do {
            let reply: (Data, HTTPURLResponse) = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    let task = session.dataTask(with: request)
                    task.delegate = Receiver(limit, redirects: redirects, continuation)
                    // Cancellation must never complete the request before the delegate owns the continuation.
                    active.withLock { $0 = task }
                    if let timeout {
                        timer = Task {
                            try await Task.sleep(for: timeout)
                            task.cancel()
                        }
                    }
                    if Task.isCancelled { task.cancel() }
                    task.resume()
                }
            } onCancel: {
                active.withLock { $0 }?.cancel()
            }
            try Task.checkCancellation()
            return reply
        } catch {
            try Task.checkCancellation()
            throw error
        }
    }

    func load(_ url: URL) async throws -> Addon {
        let address = try Address.manifest(url.absoluteString)
        return try await Addon(url: address, data: fetch(address, limit: 524288))
    }

    func catalog(at url: URL, skip: Int = 0) async throws -> CatalogResult {
        let body = try await fetch(url, limit: 6_291_456)
        guard let page = Engine.catalog(body, skip: skip) else { throw ClientError.response }
        return page
    }
}

struct Library {
    static let requestLimit = 24
    let addons: [Addon]
    var client = Client.shared

    func search(_ text: String) async throws -> [Media] {
        var urls = [URL]()
        providers: for addon in addons {
            for catalog in addon.catalogs where catalog.searchable {
                if let url = addon.endpoint("catalog", catalog.type, catalog.id, extras: ["search": text]) {
                    urls.append(url)
                    if urls.count == Self.requestLimit { break providers }
                }
            }
        }
        var seen = Set<String>()
        let pages = try await all(urls) { try await client.catalog(at: $0) }
        return pages.flatMap(\.items).filter { seen.insert($0.type + "\0" + $0.id).inserted }
    }

    func details(_ item: Media, provider: Addon?) async throws -> Details {
        let ordered = [provider].compactMap { $0 } + addons.filter { $0.url != provider?.url }
        let urls = ordered.compactMap { $0.endpoint("meta", item.type, item.id) }
        var failure: Error = ClientError.unavailable
        for url in urls {
            try Task.checkCancellation()
            do {
                let data = try await client.fetch(url, limit: 6_291_456)
                guard let meta = Engine.metadata(data), meta.item.id == item.id, meta.item.type == item.type else {
                    throw ClientError.response
                }
                return meta
            } catch { failure = error }
        }
        if !urls.isEmpty { throw failure }
        return Details(item: item, directors: [], cast: [], trailers: [], language: "", country: "")
    }

    func selection(_ media: Media, fallback: Media, resume: String? = nil) async throws -> VideoSelection? {
        guard media.type != "tv", let rows = media.videos ?? fallback.videos else { return nil }
        let preferred = resume ?? media.behaviorHints?.defaultVideoId ?? fallback.behaviorHints?.defaultVideoId ?? ""
        guard let selection = Engine.videos(rows, preferred: preferred) else { throw ClientError.response }
        return selection.seasons.isEmpty ? nil : selection
    }

    func streams(type: String, id: String) async throws -> [Stream] {
        let urls = addons.compactMap { $0.endpoint("stream", type, id) }
        let results = try await all(urls) { url in
            let data = try await client.fetch(url, limit: 6_291_456)
            guard let list = Engine.streams(data) else { throw ClientError.response }
            return list
        }
        return results.flatMap { $0 }
    }

    // Keep installation order even if the second provider finishes first.
    private func all<T: Sendable>(_ urls: [URL], load: @escaping @Sendable (URL) async throws -> T) async throws -> [T]
    {
        guard !urls.isEmpty else { throw ClientError.unsupported }
        return try await withThrowingTaskGroup(of: (Int, Result<T, Error>).self) { group in
            for (i, url) in urls.prefix(Self.requestLimit).enumerated() {
                group.addTask {
                    do { return (i, .success(try await load(url))) } catch {
                        return (i, .failure(error))
                    }
                }
            }
            var results = [(Int, T)]()
            var failure: Error = ClientError.unavailable
            for try await (index, result) in group {
                switch result {
                case .success(let value): results.append((index, value))
                case .failure(let error): if index == 0 { failure = error }
                }
            }
            try Task.checkCancellation()
            if results.isEmpty { throw failure }
            return results.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }
}
