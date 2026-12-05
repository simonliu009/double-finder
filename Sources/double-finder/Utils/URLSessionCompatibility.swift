import Foundation

/// The async URLSession convenience APIs shipped with macOS 12. Callback APIs
/// keep the same network features available to Catalina and Big Sur.
enum URLSessionCompatibility {
    static func data(for request: URLRequest, using session: URLSession) async throws
        -> (Data, URLResponse) {
        if #available(macOS 12.0, *) {
            return try await session.data(for: request)
        }

        let cancellation = SessionTaskCancellation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(Data, URLResponse), Error>) in
                let task = session.dataTask(with: request) { data, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if let data = data, let response = response {
                        continuation.resume(returning: (data, response))
                    } else {
                        continuation.resume(throwing: URLError(.badServerResponse))
                    }
                }
                cancellation.install(task)
                task.resume()
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    static func upload(for request: URLRequest, from body: Data, using session: URLSession) async throws
        -> (Data, URLResponse) {
        if #available(macOS 12.0, *) {
            return try await session.upload(for: request, from: body)
        }

        let cancellation = SessionTaskCancellation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(Data, URLResponse), Error>) in
                let task = session.uploadTask(with: request, from: body) { data, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if let response = response {
                        continuation.resume(returning: (data ?? Data(), response))
                    } else {
                        continuation.resume(throwing: URLError(.badServerResponse))
                    }
                }
                cancellation.install(task)
                task.resume()
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    /// URLSession's download task keeps large S3 objects off the heap on macOS
    /// 10.15 and 11, where AsyncBytes is unavailable.
    static func download(for request: URLRequest, using session: URLSession) async throws
        -> (URL, URLResponse) {
        let cancellation = SessionTaskCancellation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<(URL, URLResponse), Error>) in
                let task = session.downloadTask(with: request) { temporaryURL, response, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if let temporaryURL = temporaryURL, let response = response {
                        let retainedURL = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                            .appendingPathComponent("double-finder-download-\(UUID().uuidString)")
                        do {
                            try FileManager.default.moveItem(at: temporaryURL, to: retainedURL)
                            continuation.resume(returning: (retainedURL, response))
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    } else {
                        continuation.resume(throwing: URLError(.badServerResponse))
                    }
                }
                cancellation.install(task)
                task.resume()
            }
        } onCancel: {
            cancellation.cancel()
        }
    }
}

private final class SessionTaskCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var task: URLSessionTask?
    private var isCancelled = false

    func install(_ task: URLSessionTask) {
        lock.lock()
        self.task = task
        let cancelNow = isCancelled
        lock.unlock()
        if cancelNow { task.cancel() }
    }

    func cancel() {
        lock.lock()
        isCancelled = true
        let task = self.task
        lock.unlock()
        task?.cancel()
    }
}
