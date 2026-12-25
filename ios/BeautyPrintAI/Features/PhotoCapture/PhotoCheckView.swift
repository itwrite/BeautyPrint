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

                    Group {
                        Label("请人工确认", systemImage: "eye")
                            .font(.headline)
                        Text("请检查光线是否均匀、面部是否完整、是否正面平视、是否有明显模糊或遮挡。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Label("尚未接入自动检查", systemImage: "exclamationmark.triangle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                        Text("人脸位置与照片质量的自动判定依赖人脸关键点方案，任务书第 18 条第 3 项尚未确定（Apple Vision / 本地模型 / 云端模型）。本页只支持人工查看、重拍和确认，不会假装已经完成关键点识别。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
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
