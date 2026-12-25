import Foundation
import Combine

/// Holds the token outside the main actor so the network layer can read it.
private final class TokenCache: @unchecked Sendable {
    private let lock = NSLock()
    private var value: String?

    init(_ value: String?) {
        self.value = value
    }

    func get() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ value: String?) {
        lock.lock()
        self.value = value
        lock.unlock()
    }
}

/// Token storage placeholder. On device this should use Keychain, not UserDefaults.
@MainActor
final class AuthStore: ObservableObject {
    @Published private(set) var token: String?

    private let defaultsKey = "beautyprint.api.token"
    private let cache: TokenCache

    init() {
        let saved = UserDefaults.standard.string(forKey: defaultsKey)
        cache = TokenCache(saved)
        token = saved
    }

    /// Safe to call from the network layer, which is not on the main actor.
    nonisolated func currentToken() -> String? {
        cache.get()
    }

    func save(token: String) {
        cache.set(token)
        self.token = token
        UserDefaults.standard.set(token, forKey: defaultsKey)
    }

    func clear() {
        cache.set(nil)
        token = nil
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
