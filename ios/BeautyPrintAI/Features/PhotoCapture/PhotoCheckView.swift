import SwiftUI
import UIKit

struct PhotoCheckView: View {
    let image: UIImage
    var onRetake: () -> Void
    var onRecrop: () -> Void
    var onConfirm: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .background(Color.black.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("请确认照片")
                            .font(.headline)
                        Text("光线是否均匀、面部是否完整、是否正面平视、有没有明显模糊或遮挡。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("自动人脸检查尚未开通，请先人工确认。")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
                .padding()
            }

            Divider()

            HStack(spacing: 12) {
                Button("重拍") { onRetake() }
                    .buttonStyle(.bordered)
                Button("重新裁切") { onRecrop() }
                    .buttonStyle(.bordered)
                Spacer()
                Button("确认使用") { onConfirm() }
                    .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
}
