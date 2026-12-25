import Foundation

/// Minimal closed loop: login → create customer → upload photo → create design → AI task → poll result.
/// Calls Laravel only. Does not call Python.
@MainActor
final class MinimalLoopUseCase {
    private let api: APIClient

    init(api: APIClient) {
        self.api = api
    }

    func login(email: String, password: String) async throws -> AuthLoginData {
        try await api.postJSON("auth/login", body: [
            "email": email,
            "password": password,
            "device_name": "iphone-dev"
        ], authorized: false)
    }

    func createCustomer(name: String) async throws -> CustomerDTO {
        try await api.postJSON("customers", body: ["name": name])
    }

    func uploadPhoto(customerId: Int, jpegData: Data) async throws -> PhotoDTO {
        try await api.uploadPhoto("customers/\(customerId)/photos", imageData: jpegData)
    }

    func createDesign(customerId: Int, photoId: Int, title: String) async throws -> DesignDTO {
        try await api.postJSON("designs", body: [
            "customer_id": customerId,
            "customer_photo_id": photoId,
            "title": title
        ])
    }

    func startAiGenerate(designId: Int, idempotencyKey: String) async throws -> AiTaskDTO {
        try await api.postJSON("designs/\(designId)/ai-generate", body: [
            "template_id": "natural_brow",
            "template_version": "1.0",
            "idempotency_key": idempotencyKey
        ])
    }

    func fetchTask(id: String) async throws -> AiTaskDTO {
        try await api.getJSON("ai-tasks/\(id)")
    }
}
