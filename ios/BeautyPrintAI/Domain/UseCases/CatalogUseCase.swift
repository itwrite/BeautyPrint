import Foundation

/// Home / customer / design list helpers. Calls Laravel only.
@MainActor
final class CatalogUseCase {
    private let api: APIClient

    init(api: APIClient) {
        self.api = api
    }

    func listCustomers(query: String? = nil) async throws -> [CustomerDTO] {
        var params: [String: String] = [:]
        if let query {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                params["q"] = trimmed
            }
        }
        return try await api.getJSON("customers", query: params)
    }

    func getCustomer(id: Int) async throws -> CustomerDTO {
        try await api.getJSON("customers/\(id)")
    }

    func createCustomer(name: String, phone: String?, notes: String?) async throws -> CustomerDTO {
        var body: [String: Any] = ["name": name]
        if let phone, !phone.isEmpty { body["phone"] = phone }
        if let notes, !notes.isEmpty { body["notes"] = notes }
        return try await api.postJSON("customers", body: body)
    }

    func updateCustomer(id: Int, name: String, phone: String?, notes: String?) async throws -> CustomerDTO {
        var body: [String: Any] = ["name": name]
        body["phone"] = phone ?? ""
        body["notes"] = notes ?? ""
        return try await api.patchJSON("customers/\(id)", body: body)
    }

    func listDesigns(customerId: Int? = nil, limit: Int = 20) async throws -> [DesignDTO] {
        var params: [String: String] = ["limit": String(limit)]
        if let customerId {
            params["customer_id"] = String(customerId)
        }
        return try await api.getJSON("designs", query: params)
    }

    func getDesign(id: Int) async throws -> DesignDTO {
        try await api.getJSON("designs/\(id)")
    }

    func uploadPhoto(customerId: Int, jpegData: Data) async throws -> PhotoDTO {
        try await api.uploadPhoto("customers/\(customerId)/photos", imageData: jpegData)
    }

    func createDesign(customerId: Int, photoId: Int, title: String) async throws -> DesignDTO {
        try await api.postJSON("designs", body: [
            "customer_id": customerId,
            "customer_photo_id": photoId,
            "title": title,
        ])
    }

    func startAiGenerate(designId: Int, idempotencyKey: String) async throws -> AiTaskDTO {
        try await api.postJSON("designs/\(designId)/ai-generate", body: [
            "template_id": "natural_brow",
            "template_version": "1.0",
            "idempotency_key": idempotencyKey,
        ])
    }

    func fetchTask(id: String) async throws -> AiTaskDTO {
        try await api.getJSON("ai-tasks/\(id)")
    }
}
