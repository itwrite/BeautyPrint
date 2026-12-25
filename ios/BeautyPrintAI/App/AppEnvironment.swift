import Foundation
import Combine

@MainActor
final class AppEnvironment: ObservableObject {
    let apiClient: APIClient
    let authStore: AuthStore

    init(baseURL: URL = URL(string: "http://127.0.0.1:8000/api/v1")!) {
        let authStore = AuthStore()
        let apiClient = APIClient(baseURL: baseURL, tokenProvider: { authStore.currentToken() })
        self.authStore = authStore
        self.apiClient = apiClient
    }
}
