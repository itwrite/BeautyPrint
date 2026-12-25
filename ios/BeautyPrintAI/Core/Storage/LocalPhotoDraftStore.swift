import Foundation
import UIKit

struct LocalPhotoDraft: Identifiable, Codable, Hashable {
    let id: String
    let createdAt: Date
    var customerId: Int?
    var source: String
    var originalFilename: String
    var widthPx: Int?
    var heightPx: Int?
    var byteSize: Int?
    var uploadedPhotoId: Int?
    var notes: String?

    var fileURL: URL {
        LocalPhotoDraftStore.draftsDirectory.appendingPathComponent("\(id).jpg")
    }
}

/// Lightweight local JPEG drafts under Application Support. Sync: upload via Laravel photo API, then record uploadedPhotoId.
enum LocalPhotoDraftStore {
    static var draftsDirectory: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("BeautyPrint", isDirectory: true)
            .appendingPathComponent("PhotoDrafts", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private static var indexURL: URL {
        draftsDirectory.appendingPathComponent("index.json")
    }

    static func loadAll() -> [LocalPhotoDraft] {
        guard let data = try? Data(contentsOf: indexURL),
              let list = try? JSONDecoder().decode([LocalPhotoDraft].self, from: data) else {
            return []
        }
        return list.sorted { $0.createdAt > $1.createdAt }
    }

    static func save(_ draft: LocalPhotoDraft) {
        var list = loadAll()
        if let idx = list.firstIndex(where: { $0.id == draft.id }) {
            list[idx] = draft
        } else {
            list.insert(draft, at: 0)
        }
        persist(list)
    }

    static func delete(id: String) {
        var list = loadAll()
        list.removeAll { $0.id == id }
        persist(list)
        let url = draftsDirectory.appendingPathComponent("\(id).jpg")
        try? FileManager.default.removeItem(at: url)
    }

    @discardableResult
    static func createDraft(
        jpegData: Data,
        source: String,
        customerId: Int? = nil,
        originalFilename: String = "photo.jpg"
    ) throws -> LocalPhotoDraft {
        let id = UUID().uuidString.lowercased()
        let url = draftsDirectory.appendingPathComponent("\(id).jpg")
        try jpegData.write(to: url, options: .atomic)

        var width: Int?
        var height: Int?
        if let image = UIImage(data: jpegData) {
            width = Int(image.size.width * image.scale)
            height = Int(image.size.height * image.scale)
        }

        let draft = LocalPhotoDraft(
            id: id,
            createdAt: Date(),
            customerId: customerId,
            source: source,
            originalFilename: originalFilename,
            widthPx: width,
            heightPx: height,
            byteSize: jpegData.count,
            uploadedPhotoId: nil,
            notes: nil
        )
        save(draft)
        return draft
    }

    static func jpegData(for draft: LocalPhotoDraft) -> Data? {
        try? Data(contentsOf: draft.fileURL)
    }

    static func markUploaded(id: String, photoId: Int) {
        var list = loadAll()
        guard let idx = list.firstIndex(where: { $0.id == id }) else { return }
        list[idx].uploadedPhotoId = photoId
        persist(list)
    }

    private static func persist(_ list: [LocalPhotoDraft]) {
        guard let data = try? JSONEncoder().encode(list) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}
