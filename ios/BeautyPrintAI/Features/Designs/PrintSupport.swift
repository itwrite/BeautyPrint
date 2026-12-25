import UIKit

enum PrintSupport {
    /// Presents the system print panel (AirPrint). Paper size and printer model stay with the system UI.
    @MainActor
    static func present(image: UIImage, jobName: String = "BeautyPrint 预览") {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.jobName = jobName
        info.outputType = .photo
        controller.printInfo = info
        controller.printingItem = image
        controller.present(animated: true, completionHandler: nil)
    }
}
