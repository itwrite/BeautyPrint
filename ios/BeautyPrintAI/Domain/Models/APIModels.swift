import Foundation

struct AuthLoginData: Decodable {
    let token: String
    let tokenType: String?
    let user: UserDTO

    enum CodingKeys: String, CodingKey {
        case token
        case tokenType = "token_type"
        case user
    }
}

struct UserDTO: Decodable, Identifiable {
    let id: Int
    let name: String
    let email: String
}

struct CustomerDTO: Decodable, Identifiable {
    let id: Int
    let name: String
    let phone: String?
}

struct PhotoDTO: Decodable, Identifiable {
    let id: Int
    let customerId: Int?
    let mimeType: String?
    let widthPx: Int?
    let heightPx: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case customerId = "customer_id"
        case mimeType = "mime_type"
        case widthPx = "width_px"
        case heightPx = "height_px"
    }
}

struct DesignDTO: Decodable, Identifiable {
    let id: Int
    let customerId: Int
    let customerPhotoId: Int?
    let title: String?
    let status: String

    enum CodingKeys: String, CodingKey {
        case id
        case customerId = "customer_id"
        case customerPhotoId = "customer_photo_id"
        case title
        case status
    }
}

struct AiTaskDTO: Decodable, Identifiable {
    let id: String
    let designId: Int
    let type: String
    let status: String
    let aiJobId: String?
    let result: AiTaskResultDTO?
    let errorCode: String?
    let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case id
        case designId = "design_id"
        case type
        case status
        case aiJobId = "ai_job_id"
        case result
        case errorCode = "error_code"
        case errorMessage = "error_message"
    }
}

struct AiTaskResultDTO: Decodable {
    let provider: String?
    let isMock: Bool?
    let modelVersion: String?
    let confidence: Double?
    let leftBrowPath: [PathCommandDTO]?
    let rightBrowPath: [PathCommandDTO]?

    enum CodingKeys: String, CodingKey {
        case provider
        case isMock = "is_mock"
        case modelVersion = "model_version"
        case confidence
        case leftBrowPath = "left_brow_path"
        case rightBrowPath = "right_brow_path"
    }
}

struct PathCommandDTO: Decodable {
    let cmd: String?
    let x: Double?
    let y: Double?
}
