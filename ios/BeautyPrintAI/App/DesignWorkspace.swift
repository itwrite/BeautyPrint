import Foundation
import SwiftUI
import UIKit
import Combine

enum AppTab: Hashable {
    case home
    case customers
    case design
    case print
}

/// Shared studio state across the four prototype tabs.
@MainActor
final class DesignWorkspace: ObservableObject {
    @Published var selectedTab: AppTab = .home

    @Published var customerName: String = ""
    @Published var notes: String = ""
    @Published var photo: UIImage?
    @Published var photoId: Int?
    @Published var designId: Int?
    @Published var designTitle: String = ""

    @Published var selectedTemplate: String = "自然眉"
    @Published var aiResult: AiTaskResultDTO?
    @Published var peakHeight: Double = 50
    @Published var tailLength: Double = 50
    @Published var symmetry: Double = 80

    @Published var paperSize: String = "A4"
    @Published var widthMM: String = "60"
    @Published var heightMM: String = "25"
    @Published var mirrorPrint: Bool = false

    static let templates = ["自然眉", "标准眉", "柔雾眉", "弯月眉", "平直眉", "定制眉"]

    var templateId: String {
        switch selectedTemplate {
        case "标准眉": return "standard_brow"
        case "柔雾眉": return "soft_powder_brow"
        case "弯月眉": return "crescent_brow"
        case "平直眉": return "straight_brow"
        case "定制眉": return "custom_brow"
        default: return "natural_brow"
        }
    }

    func resetForNewDesign() {
        customerName = ""
        notes = ""
        photo = nil
        photoId = nil
        designId = nil
        designTitle = ""
        aiResult = nil
        selectedTemplate = "自然眉"
        peakHeight = 50
        tailLength = 50
        symmetry = 80
    }

    func applyLoadedDesign(
        designId: Int,
        title: String?,
        photo: UIImage?,
        photoId: Int?,
        aiResult: AiTaskResultDTO?
    ) {
        self.designId = designId
        self.designTitle = title ?? ""
        self.photo = photo
        self.photoId = photoId
        self.aiResult = aiResult
    }
}
