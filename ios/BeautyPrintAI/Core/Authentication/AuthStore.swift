import Foundation
import Combine

/// Token storage placeholder. On device this should use Keychain, not UserDefaults.
@MainActor
final class AuthStore: ObservableObject {
    @Published private(set) var token: String?

    private let defaultsKey = "beautyprint.api.token"

    init() {
        token = UserDefaults.standard.string(forKey: defaultsKey)
    }

    func save(token: String) {
        self.token = token
        UserDefaults.standard.set(token, forKey: defaultsKey)
    }

    func clear() {
        token = nil
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }
}
