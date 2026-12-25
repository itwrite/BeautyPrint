import Foundation
import Combine

/// Token storage placeholder. On device this should use Keychain, not UserDefaults.
@MainActor
final class AuthStore: ObservableObject {
    @Published private(set) var token: String?

    private let defaultsKey = "beautyprint.api.token"
    private let lock = NSLock()
    private var storedToken: String?

    init() {
        let saved = UserDefaults.standard.string(forKey: defaultsKey)
        storedToken = saved
        token = saved
    }

    /// Safe to call from the network layer, which is not on the main actor.
    nonisolated func currentToken() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storedToken
    }

    func save(token: String) {
        lock.lock()
        storedToken = token
        lock.unlock()
        self.token = token
        UserDefaults.standard.set(token, forKey: defaultsKey)
    }

    func clear() {
        lock.lock()
        storedToken = nil
        lock.unlock()
        token = nil
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
