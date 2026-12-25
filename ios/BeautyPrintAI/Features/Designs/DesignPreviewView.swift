import SwiftUI
import UIKit

/// Formal design screen: C-end preview on the photo, B-end print via system AirPrint.
struct DesignPreviewView: View {
    @EnvironmentObject private var environment: AppEnvironment

    let designId: Int
    var initialImage: UIImage? = nil

    @State private var design: DesignDetailDTO?
    @State private var photo: UIImage?
    @State private var aiResult: AiTaskResultDTO?
    @State private var busy = false
    @State private var generating = false
    @State private var errorText: String?
    @State private var statusText: String?

    var body: some View {
        VStack(spacing: 0) {
            previewArea
            Divider()
            controls
        }
        .navigationTitle(design?.displayTitle ?? "预览")
        .navigationBarTitleDisplayMode(.inline)
        .task { await bootstrap() }
    }

    private var previewArea: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.92)
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                        .overlay {
                            BrowOverlayView(result: aiResult)
                        }
                } else if busy {
                    ProgressView()
                        .tint(.white)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.largeTitle)
                        Text("暂无照片")
                            .font(.subheadline)
                    }
                    .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .overlay(alignment: .top) {
            if let banner = bannerText {
                Text(banner)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .padding()
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if let statusText {
                Text(statusText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Button {
                    Task { await generatePreview() }
                } label: {
                    Label(generating ? "生成中…" : "生成眉形预览", systemImage: "wand.and.stars")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(busy || generating || photo == nil)

                Button {
                    printCurrent()
                } label: {
                    Label("打印", systemImage: "printer")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(photo == nil)
            }

            Text("预览给顾客看效果；打印走系统打印面板，可选 AirPrint 打印机。纸张与校准以系统为准。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.systemBackground))
    }

    private var bannerText: String? {
        if aiResult?.isDemonstration == true {
            return "当前是示意眉形，不是真实智能设计结果"
        }
        return nil
    }

    private func bootstrap() async {
        busy = true
        errorText = nil
        defer { busy = false }

        if let initialImage {
            photo = initialImage
        }

        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let detail = try await useCase.getDesign(id: designId)
            design = detail
            aiResult = detail.latestAiResult

            if photo == nil, let photoId = detail.customerPhotoId {
                let data = try await useCase.downloadPhoto(id: photoId)
                photo = UIImage(data: data)
            }
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func generatePreview() async {
        generating = true
        errorText = nil
        statusText = "正在生成预览…"
        defer { generating = false }

        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            var task = try await useCase.startAiGenerate(designId: designId, idempotencyKey: UUID().uuidString)
            // Vision-model generation can take longer than the old mock; poll up to ~3 minutes.
            for _ in 0..<180 {
                if task.status == "succeeded" || task.status == "failed" || task.status == "cancelled" {
                    break
                }
                try await Task.sleep(nanoseconds: 1_000_000_000)
                task = try await useCase.fetchTask(id: task.id)
            }

            if task.status == "succeeded" {
                aiResult = task.result
                if task.result?.isDemonstration == true {
                    statusText = "已生成示意眉形，仅供预览参考。"
                } else {
                    statusText = "预览已更新。"
                }
                design = try await useCase.getDesign(id: designId)
            } else {
                statusText = nil
                errorText = task.errorMessage ?? "生成没有完成，请稍后再试。"
            }
        } catch {
            statusText = nil
            errorText = error.localizedDescription
        }
    }

    private func printCurrent() {
        guard let photo else { return }
        let composite = BrowPathDrawing.composePreview(photo: photo, result: aiResult)
        PrintSupport.present(image: composite, jobName: design?.displayTitle ?? "BeautyPrint 预览")
    }
}
