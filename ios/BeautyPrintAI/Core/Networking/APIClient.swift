import Foundation
import UIKit

enum APIError: Error, LocalizedError {
    case invalidResponse
    case server(code: String, message: String)
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "服务器返回了无法识别的内容，请检查接口地址。"
        case .server(_, let message):
            return message
        case .http(let code):
            if code == 401 {
                return "登录已失效，请重新登录。"
            }
            if code == 404 {
                return "找不到对应内容。"
            }
            return "网络请求失败（(code)）。"
        }
    }
}

struct APIEnvelope<T: Decodable>: Decodable {
    let data: T
}

struct APIFailure: Decodable {
    let code: String
    let message: String
}

private final class BaseURLBox: @unchecked Sendable {
    private let lock = NSLock()
    private var url: URL

    init(_ url: URL) {
        self.url = url
    }

    func get() -> URL {
        lock.lock()
        defer { lock.unlock() }
        return url
    }

    func set(_ url: URL) {
        lock.lock()
        self.url = url
        lock.unlock()
    }
}

final class APIClient: @unchecked Sendable {
    private let baseURLBox: BaseURLBox
    private let session: URLSession
    private let tokenProvider: @Sendable () -> String?

    init(baseURL: URL, tokenProvider: @escaping @Sendable () -> String?, session: URLSession = .shared) {
        self.baseURLBox = BaseURLBox(baseURL)
        self.tokenProvider = tokenProvider
        self.session = session
    }

    func updateBaseURL(_ url: URL) {
        baseURLBox.set(url)
    }

    func postJSON<T: Decodable>(_ path: String, body: [String: Any], authorized: Bool = true) async throws -> T {
        var request = try makeRequest(path: path, method: "POST", authorized: authorized)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await send(request)
    }

    func patchJSON<T: Decodable>(_ path: String, body: [String: Any]) async throws -> T {
        var request = try makeRequest(path: path, method: "PATCH", authorized: true)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await send(request)
    }

    func getJSON<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        let request = try makeRequest(path: path, method: "GET", authorized: true, query: query)
        return try await send(request)
    }

    func uploadPhoto<T: Decodable>(_ path: String, imageData: Data, filename: String = "photo.jpg") async throws -> T {
        // Shared by every upload path. Recompress here so drafts saved at full camera size also fit PHP's upload limit.
        let uploadData = ImageProcessing.uploadJPEG(from: imageData)
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = try makeRequest(path: path, method: "POST", authorized: true)
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"photo\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(uploadData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body
        return try await send(request)
    }

    /// Downloads raw bytes (for photo preview). Not wrapped in the JSON envelope.
    func downloadData(_ path: String) async throws -> Data {
        let request = try makeRequest(path: path, method: "GET", authorized: true)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            if let failure = try? JSONDecoder().decode(APIFailure.self, from: data) {
                throw APIError.server(code: failure.code, message: failure.message)
            }
            throw APIError.http(http.statusCode)
        }
        return data
    }

    private func makeRequest(path: String, method: String, authorized: Bool, query: [String: String] = [:]) throws -> URLRequest {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(url: baseURLBox.get().appendingPathComponent(trimmed), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidResponse
        }
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw APIError.invalidResponse }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if authorized, let token = tokenProvider() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if (200..<300).contains(http.statusCode) {
            let envelope = try JSONDecoder().decode(APIEnvelope<T>.self, from: data)
            return envelope.data
        }
        if let failure = try? JSONDecoder().decode(APIFailure.self, from: data) {
            throw APIError.server(code: failure.code, message: failure.message)
        }
        throw APIError.http(http.statusCode)
    }
}
