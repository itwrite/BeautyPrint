import SwiftUI
import AVFoundation
import UIKit

struct CameraCaptureView: View {
    var onCaptured: (UIImage) -> Void
    var onCancel: () -> Void
    var onUseLibrary: () -> Void

    @StateObject private var model = CameraCaptureModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if model.isRunning {
                CameraPreview(session: model.session)
                    .ignoresSafeArea()

                FaceGuideOverlay()
                    .allowsHitTesting(false)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.white)
                    Text(model.statusMessage)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .padding(.horizontal)
                    if model.canOpenSettings {
                        Button("打开系统设置") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Button("改用相册导入") { onUseLibrary() }
                        .buttonStyle(.bordered)
                        .tint(.white)
                }
            }

            VStack {
                Spacer()
                HStack(spacing: 40) {
                    Button("返回") { onCancel() }
                        .foregroundStyle(.white)

                    Button {
                        model.capturePhoto { image in
                            if let image {
                                onCaptured(image)
                            }
                        }
                    } label: {
                        Circle()
                            .fill(.white)
                            .frame(width: 72, height: 72)
                            .overlay(Circle().stroke(.white.opacity(0.4), lineWidth: 4).padding(-4))
                    }
                    .disabled(!model.isRunning)

                    Button("相册") { onUseLibrary() }
                        .foregroundStyle(.white)
                }
                .padding(.bottom, 28)
            }
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }
}

private struct FaceGuideOverlay: View {
    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width * 0.72, 320)
            let h = w * 1.25
            ZStack {
                Color.black.opacity(0.28)
                    .mask(
                        Rectangle()
                            .overlay(
                                Ellipse()
                                    .frame(width: w, height: h)
                                    .blendMode(.destinationOut)
                            )
                            .compositingGroup()
                    )

                Ellipse()
                    .stroke(Color.white.opacity(0.85), lineWidth: 2)
                    .frame(width: w, height: h)

                VStack {
                    Spacer()
                    Text("请将面部置于椭圆框内，正面平视，光线均匀")
                        .font(.footnote)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 110)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.videoPreviewLayer.session = session
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

@MainActor
final class CameraCaptureModel: NSObject, ObservableObject {
    let session = AVCaptureSession()
    @Published var isRunning = false
    @Published var statusMessage = "正在准备相机…"
    @Published var canOpenSettings = false

    private let output = AVCapturePhotoOutput()
    private var continuation: ((UIImage?) -> Void)?
    private var configured = false

    func start() {
        Task { await prepareAndStart() }
    }

    func stop() {
        if session.isRunning {
            session.stopRunning()
        }
        isRunning = false
    }

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        guard isRunning else {
            completion(nil)
            return
        }
        continuation = completion
        let settings = AVCapturePhotoSettings()
        output.capturePhoto(with: settings, delegate: self)
    }

    private func prepareAndStart() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if !granted {
                statusMessage = "未获得相机权限。可在系统设置中开启，或改用相册导入。"
                canOpenSettings = true
                isRunning = false
                return
            }
        default:
            statusMessage = "相机权限被拒绝。可在系统设置中开启，或改用相册导入。"
            canOpenSettings = true
            isRunning = false
            return
        }

        do {
            try configureSessionIfNeeded()
        } catch {
            statusMessage = "当前设备无法使用相机。请改用相册导入。\n\(error.localizedDescription)"
            canOpenSettings = false
            isRunning = false
            return
        }

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .userInitiated).async { [session] in
                if !session.isRunning {
                    session.startRunning()
                }
                cont.resume()
            }
        }
        isRunning = session.isRunning
        if !isRunning {
            statusMessage = "相机未能启动。请改用相册导入。"
        }
    }

    private func configureSessionIfNeeded() throws {
        guard !configured else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            throw CameraError.unavailable
        }
        session.addInput(input)

        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            throw CameraError.unavailable
        }
        session.addOutput(output)
        session.commitConfiguration()
        configured = true
    }

    enum CameraError: Error {
        case unavailable
    }
}

extension CameraCaptureModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = photo.fileDataRepresentation()
        let image = data.flatMap(UIImage.init(data:))
        Task { @MainActor in
            let callback = continuation
            continuation = nil
            callback?(image?.fixedOrientation())
        }
    }
}
