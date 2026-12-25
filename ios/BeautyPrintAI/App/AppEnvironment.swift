import Foundation
import Combine

@MainActor
final class AppEnvironment: ObservableObject {
    static let defaultAPIBaseURL = "http://127.0.0.1:8000/api/v1"
    private static let defaultsKey = "beautyprint.api.baseURL"

    let apiClient: APIClient
    let authStore: AuthStore

    @Published private(set) var apiBaseURLString: String

    private var cancellables = Set<AnyCancellable>()

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.defaultsKey)
        let resolved = Self.normalizedAPIBaseURL(saved ?? Self.defaultAPIBaseURL)
            ?? URL(string: Self.defaultAPIBaseURL)!
        let authStore = AuthStore()
        let apiClient = APIClient(baseURL: resolved, tokenProvider: { authStore.currentToken() })
        self.authStore = authStore
        self.apiClient = apiClient
        self.apiBaseURLString = resolved.absoluteString

        // RootView reads authStore.token through this environment object.
        // Forward nested ObservableObject changes so login/logout refresh immediately.
        authStore.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    /// Saves a new Laravel API address. Returns an error message when the text is not a usable URL.
    /// Changing the address signs out, because a token belongs to the server that issued it.
    @discardableResult
    func updateAPIBaseURL(_ raw: String) -> String? {
        guard let url = Self.normalizedAPIBaseURL(raw) else {
            return "请输入有效地址，例如 http://127.0.0.1:8000 或 http://172.20.10.2:8010"
        }
        let next = url.absoluteString
        if next != apiBaseURLString {
            authStore.clear()
        }
        apiClient.updateBaseURL(url)
        apiBaseURLString = next
        UserDefaults.standard.set(next, forKey: Self.defaultsKey)
        return nil
    }

    static func normalizedAPIBaseURL(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") {
            text = "http://" + text
        }
        guard var components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host,
              !host.isEmpty else {
            return nil
        }
        components.scheme = scheme
        var path = components.path
        while path.hasSuffix("/") {
            path.removeLast()
        }
        if path.isEmpty {
            path = "/api/v1"
        } else if !path.hasSuffix("/api/v1") {
            path += "/api/v1"
        }
        components.path = path
        components.query = nil
        components.fragment = nil
        return components.url
    }
}
