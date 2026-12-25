import SwiftUI
import PhotosUI
import UIKit

/// Capture flow: source → camera/import → crop/rotate → check → confirm.
/// Face landmark / auto quality scoring are not claimed (spec undecided).
struct PhotoCaptureFlowView: View {
    var customerId: Int? = nil
    var preconfirmedConsent: Bool = false
    var onCancel: () -> Void
    var onComplete: (CapturedPhoto) -> Void

    private enum Step {
        case source
        case camera
        case crop(original: UIImage, source: String)
        case check(original: UIImage, cropped: UIImage, source: String)
    }

    @State private var step: Step = .source
    @State private var consentConfirmed = false

    init(customerId: Int? = nil, preconfirmedConsent: Bool = false, onCancel: @escaping () -> Void, onComplete: @escaping (CapturedPhoto) -> Void) {
        self.customerId = customerId
        self.preconfirmedConsent = preconfirmedConsent
        self.onCancel = onCancel
        self.onComplete = onComplete
        _consentConfirmed = State(initialValue: preconfirmedConsent)
    }
    @State private var pickerItem: PhotosPickerItem?
    @State private var errorText: String?
    @State private var showLibraryPicker = false

    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case .source:
                    PhotoSourcePickerView(
                        consentConfirmed: $consentConfirmed,
                        errorText: errorText,
                        onCamera: {
                            guard consentConfirmed else {
                                errorText = "请先确认已获得拍照授权。"
                                return
                            }
                            errorText = nil
                            step = .camera
                        },
                        onLibrary: {
                            guard consentConfirmed else {
                                errorText = "请先确认已获得拍照授权。"
                                return
                            }
                            errorText = nil
                            showLibraryPicker = true
                        }
                    )
                case .camera:
                    CameraCaptureView(
                        onCaptured: { image in
                            step = .crop(original: image, source: "camera")
                        },
                        onCancel: { step = .source },
                        onUseLibrary: {
                            step = .source
                            showLibraryPicker = true
                        }
                    )
                case .crop(let original, let source):
                    PhotoCropView(
                        image: original,
                        onCancel: { step = .source },
                        onConfirm: { cropped in
                            step = .check(original: original, cropped: cropped, source: source)
                        }
                    )
                case .check(let original, let cropped, let source):
                    PhotoCheckView(
                        image: cropped,
                        onRetake: { step = .source },
                        onRecrop: { step = .crop(original: original, source: source) },
                        onConfirm: {
                            finish(image: cropped, source: source)
                        }
                    )
                }
            }
            .navigationTitle(title(for: step))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { onCancel() }
                }
            }
            .photosPicker(isPresented: $showLibraryPicker, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task { await loadLibraryItem(item) }
            }
        }
    }

    private func title(for step: Step) -> String {
        switch step {
        case .source: return "添加照片"
        case .camera: return "拍照"
        case .crop: return "裁切与旋转"
        case .check: return "确认照片"
        }
    }

    private func loadLibraryItem(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                await MainActor.run { errorText = "无法读取所选照片。" }
                return
            }
            await MainActor.run {
                errorText = nil
                step = .crop(original: image.fixedOrientation(), source: "library")
                pickerItem = nil
            }
        } catch {
            await MainActor.run {
                errorText = error.localizedDescription
                pickerItem = nil
            }
        }
    }

    private func finish(image: UIImage, source: String) {
        guard let jpeg = ImageProcessing.normalizedJPEG(from: image) else {
            errorText = "无法生成可用的照片文件。"
            return
        }
        do {
            let draft = try LocalPhotoDraftStore.createDraft(
                jpegData: jpeg,
                source: source,
                customerId: customerId,
                originalFilename: source == "camera" ? "camera.jpg" : "library.jpg"
            )
            let finalImage = UIImage(data: jpeg) ?? image
            onComplete(CapturedPhoto(image: finalImage, jpegData: jpeg, draft: draft, source: source))
        } catch {
            errorText = error.localizedDescription
        }
    }
}
