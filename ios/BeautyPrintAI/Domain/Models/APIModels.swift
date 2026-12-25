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

struct CustomerDTO: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let phone: String?
    let notes: String?
    let createdAt: String?
    let updatedAt: String?
    let photos: [PhotoDTO]?
    let designs: [DesignDTO]?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case phone
        case notes
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case photos
        case designs
    }
}

struct PhotoDTO: Decodable, Identifiable, Hashable {
    let id: Int
    let customerId: Int?
    let mimeType: String?
    let widthPx: Int?
    let heightPx: Int?
    let byteSize: Int?
    let originalFilename: String?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case customerId = "customer_id"
        case mimeType = "mime_type"
        case widthPx = "width_px"
        case heightPx = "height_px"
        case byteSize = "byte_size"
        case originalFilename = "original_filename"
        case createdAt = "created_at"
    }
}

struct DesignDTO: Decodable, Identifiable, Hashable {
    let id: Int
    let customerId: Int?
    let customerPhotoId: Int?
    let customerName: String?
    let title: String?
    let status: String
    let currentRevision: Int?
    let createdAt: String?
    let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case customerId = "customer_id"
        case customerPhotoId = "customer_photo_id"
        case customerName = "customer_name"
        case title
        case status
        case currentRevision = "current_revision"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    var displayTitle: String {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "未命名方案" : trimmed
    }

    var statusLabel: String {
        switch status {
        case "draft": return "草稿"
        case "ready": return "已完成"
        case "archived": return "已归档"
        default: return status
        }
    }
}

struct DesignDetailDTO: Decodable, Identifiable {
    let id: Int
    let customerId: Int?
    let customerPhotoId: Int?
    let customerName: String?
    let title: String?
    let status: String
    let currentRevision: Int?
    let createdAt: String?
    let updatedAt: String?
    let latestAiResult: AiTaskResultDTO?

    enum CodingKeys: String, CodingKey {
        case id
        case customerId = "customer_id"
        case customerPhotoId = "customer_photo_id"
        case customerName = "customer_name"
        case title
        case status
        case currentRevision = "current_revision"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case latestAiResult = "latest_ai_result"
    }

    var displayTitle: String {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "未命名方案" : trimmed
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

struct AiTaskResultDTO: Decodable, Hashable {
    let provider: String?
    let isMock: Bool?
    let modelVersion: String?
    let confidence: Double?
    let leftBrowPath: [PathCommandDTO]?
    let rightBrowPath: [PathCommandDTO]?

    init(provider: String?, isMock: Bool?, modelVersion: String?, confidence: Double?, leftBrowPath: [PathCommandDTO]?, rightBrowPath: [PathCommandDTO]?) {
        self.provider = provider
        self.isMock = isMock
        self.modelVersion = modelVersion
        self.confidence = confidence
        self.leftBrowPath = leftBrowPath
        self.rightBrowPath = rightBrowPath
    }

    enum CodingKeys: String, CodingKey {
        case provider
        case isMock = "is_mock"
        case modelVersion = "model_version"
        case confidence
        case leftBrowPath = "left_brow_path"
        case rightBrowPath = "right_brow_path"
    }

    var isDemonstration: Bool {
        isMock == true
    }
}

struct PathCommandDTO: Decodable, Hashable {
    let cmd: String?
    let x: Double?
    let y: Double?
    let x1: Double?
    let y1: Double?
    let x2: Double?
    let y2: Double?

    init(cmd: String?, x: Double?, y: Double?, x1: Double? = nil, y1: Double? = nil, x2: Double? = nil, y2: Double? = nil) {
        self.cmd = cmd
        self.x = x
        self.y = y
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }
}
