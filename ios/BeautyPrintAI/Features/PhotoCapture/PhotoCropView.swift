import SwiftUI
import UIKit

struct PhotoCropView: View {
    let image: UIImage
    var onCancel: () -> Void
    var onConfirm: (UIImage) -> Void

    @State private var workingImage: UIImage
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    init(image: UIImage, onCancel: @escaping () -> Void, onConfirm: @escaping (UIImage) -> Void) {
        self.image = image
        self.onCancel = onCancel
        self.onConfirm = onConfirm
        _workingImage = State(initialValue: image.fixedOrientation())
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                let frame = cropFrame(in: geo.size)
                ZStack {
                    Color.black
                    Image(uiImage: workingImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: workingImage.size.width * displayBaseScale(in: frame) * scale,
                               height: workingImage.size.height * displayBaseScale(in: frame) * scale)
                        .offset(offset)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        .gesture(SimultaneousGesture(dragGesture, magnifyGesture))

                    CropMask(frame: frame)
                        .allowsHitTesting(false)

                    RoundedRectangle(cornerRadius: 2)
                        .stroke(Color.white, lineWidth: 1.5)
                        .frame(width: frame.width, height: frame.height)
                }
            }

            VStack(spacing: 12) {
                Text("双指缩放，拖动调整；裁切框为竖向 3:4，适合正面脸部。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                HStack(spacing: 20) {
                    Button {
                        workingImage = ImageProcessing.rotate(workingImage, degrees: -90)
                        resetTransform()
                    } label: {
                        Label("左转", systemImage: "rotate.left")
                    }

                    Button {
                        workingImage = ImageProcessing.rotate(workingImage, degrees: 90)
                        resetTransform()
                    } label: {
                        Label("右转", systemImage: "rotate.right")
                    }

                    Button {
                        resetTransform()
                    } label: {
                        Label("复位", systemImage: "arrow.counterclockwise")
                    }
                }
                .buttonStyle(.bordered)

                HStack {
                    Button("返回") { onCancel() }
                    Spacer()
                    Button("完成裁切") {
                        if let cropped = renderCropped() {
                            onConfirm(cropped)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
            .padding(.top, 12)
            .background(Color(.systemBackground))
        }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
            }
    }

    private var magnifyGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                scale = max(1, lastScale * value)
            }
            .onEnded { _ in
                lastScale = scale
            }
    }

    private func resetTransform() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }

    private func cropFrame(in size: CGSize) -> CGRect {
        let maxW = size.width * 0.86
        let maxH = size.height * 0.78
        var width = maxW
        var height = width * 4 / 3
        if height > maxH {
            height = maxH
            width = height * 3 / 4
        }
        return CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) / 2,
            width: width,
            height: height
        )
    }

    private func displayBaseScale(in frame: CGRect) -> CGFloat {
        let iw = workingImage.size.width
        let ih = workingImage.size.height
        guard iw > 0, ih > 0 else { return 1 }
        // Cover the crop frame at scale == 1
        return max(frame.width / iw, frame.height / ih)
    }

    private func renderCropped() -> UIImage? {
        let oriented = workingImage.fixedOrientation()
        guard let cg = oriented.cgImage else { return nil }

        // Reconstruct the same geometry as on screen using a virtual canvas matching crop frame.
        // At scale 1, image is sized to cover crop frame; offset is in screen points.
        let frameW: CGFloat = 300
        let frameH = frameW * 4 / 3
        let base = max(frameW / oriented.size.width, frameH / oriented.size.height)
        let drawnW = oriented.size.width * base * scale
        let drawnH = oriented.size.height * base * scale

        // Image center relative to crop frame center, in crop-frame points
        let imageOriginX = (frameW - drawnW) / 2 + offset.width
        let imageOriginY = (frameH - drawnH) / 2 + offset.height

        // Crop frame in image pixel space
        let pixelPerPointX = CGFloat(cg.width) / drawnW
        let pixelPerPointY = CGFloat(cg.height) / drawnH
        let cropInImage = CGRect(
            x: -imageOriginX * pixelPerPointX,
            y: -imageOriginY * pixelPerPointY,
            width: frameW * pixelPerPointX,
            height: frameH * pixelPerPointY
        ).integral

        let bounds = CGRect(x: 0, y: 0, width: cg.width, height: cg.height)
        let clamped = cropInImage.intersection(bounds)
        guard clamped.width > 2, clamped.height > 2,
              let cropped = cg.cropping(to: clamped) else {
            return oriented
        }
        return UIImage(cgImage: cropped, scale: 1, orientation: .up)
    }
}

private struct CropMask: View {
    let frame: CGRect

    var body: some View {
        GeometryReader { geo in
            Path { path in
                path.addRect(CGRect(origin: .zero, size: geo.size))
                path.addRect(frame)
            }
            .fill(Color.black.opacity(0.45), style: FillStyle(eoFill: true))
        }
    }
}
