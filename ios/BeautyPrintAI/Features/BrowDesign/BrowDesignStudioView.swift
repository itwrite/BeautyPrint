import SwiftUI
import UIKit

struct BrowDesignStudioView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var workspace: DesignWorkspace

    @State private var generating = false
    @State private var errorText: String?
    @State private var statusText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                Text("眉形设计")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.ink)
                    .padding(.top, 8)

                panel {
                    Text("选择眉形模板")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 8)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 9) {
                        ForEach(DesignWorkspace.templates, id: \.self) { name in
                            Button {
                                workspace.selectedTemplate = name
                            } label: {
                                VStack(spacing: 7) {
                                    RoundedRectangle(cornerRadius: 9)
                                        .fill(Color(red: 0.85, green: 0.76, blue: 0.72))
                                        .frame(height: 38)
                                        .overlay {
                                            Capsule()
                                                .stroke(Color(red: 0.40, green: 0.29, blue: 0.26), lineWidth: 4)
                                                .frame(width: 42, height: 10)
                                                .rotationEffect(.degrees(-4))
                                        }
                                    Text(name)
                                        .font(.caption)
                                        .foregroundStyle(workspace.selectedTemplate == name ? Color(red: 0.60, green: 0.40, blue: 0.39) : AppTheme.ink)
                                }
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(workspace.selectedTemplate == name ? Color(red: 0.98, green: 0.95, blue: 0.95) : AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 13)
                                        .stroke(workspace.selectedTemplate == name ? AppTheme.pink : AppTheme.line, lineWidth: workspace.selectedTemplate == name ? 2 : 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 13))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                panel {
                    Text(workspace.aiResult?.isDemonstration == true ? "AI 设计预览（演示效果）" : "AI 设计预览")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 8)

                    ZStack {
                        Color(red: 0.90, green: 0.82, blue: 0.78)
                        if let photo = workspace.photo {
                            Image(uiImage: photo)
                                .resizable()
                                .scaledToFit()
                                .overlay {
                                    BrowOverlayView(result: adjustedResult)
                                }
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "face.smiling")
                                    .font(.largeTitle)
                                Text("请先在「新建设计」添加照片")
                                    .font(.footnote)
                            }
                            .foregroundStyle(Color(red: 0.55, green: 0.40, blue: 0.38))
                        }
                    }
                    .frame(height: 250)
                    .clipShape(RoundedRectangle(cornerRadius: 17))

                    if workspace.aiResult?.isDemonstration == true {
                        Text("当前显示的是示意眉形，不是真实智能设计结果。")
                            .font(.caption2)
                            .foregroundStyle(Color(red: 0.55, green: 0.47, blue: 0.44))
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(red: 0.97, green: 0.94, blue: 0.93))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .padding(.top, 8)
                    }

                    Button {
                        Task { await generateAI() }
                    } label: {
                        HStack {
                            if generating { ProgressView().tint(.white) }
                            Text(generating ? "生成中…" : "✧ 生成 AI 眉形方案")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(canGenerate ? AppTheme.pink : AppTheme.pink.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                    }
                    .disabled(!canGenerate || generating)
                    .padding(.top, 10)
                }

                panel {
                    Text("手动调整")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 4)
                    Text("以下滑杆仅用于界面演示，不会写入真实设计文件。")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 8)

                    sliderRow("眉峰高度", value: $workspace.peakHeight)
                    sliderRow("眉尾长度", value: $workspace.tailLength)
                    sliderRow("左右对称度", value: $workspace.symmetry)
                }

                if let errorText {
                    Text(errorText).font(.footnote).foregroundStyle(.red)
                }
                if let statusText {
                    Text(statusText).font(.footnote).foregroundStyle(AppTheme.muted)
                }

                Button {
                    workspace.selectedTab = .print
                } label: {
                    Text("确认设计，进入打印")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppTheme.pink)
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                }
            }
            .padding(18)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
    }

    private var canGenerate: Bool {
        workspace.designId != nil && workspace.photo != nil
    }

    /// Demo-only visual tweak from sliders; not a real design document edit.
    private var adjustedResult: AiTaskResultDTO? {
        guard let result = workspace.aiResult else { return nil }
        let peak = (workspace.peakHeight - 50) / 500
        let tail = (workspace.tailLength - 50) / 400
        let sym = workspace.symmetry / 100

        func shift(_ commands: [PathCommandDTO]?, yDelta: Double, xScale: Double) -> [PathCommandDTO]? {
            guard let commands else { return nil }
            return commands.map { cmd in
                PathCommandDTO(
                    cmd: cmd.cmd,
                    x: cmd.x.map { 0.5 + ($0 - 0.5) * xScale + tail * ($0 > 0.5 ? 1 : -1) },
                    y: cmd.y.map { $0 + yDelta },
                    x1: cmd.x1.map { 0.5 + ($0 - 0.5) * xScale },
                    y1: cmd.y1.map { $0 + yDelta },
                    x2: cmd.x2.map { 0.5 + ($0 - 0.5) * xScale },
                    y2: cmd.y2.map { $0 + yDelta }
                )
            }
        }

        return AiTaskResultDTO(
            provider: result.provider,
            isMock: result.isMock,
            modelVersion: result.modelVersion,
            confidence: result.confidence,
            leftBrowPath: shift(result.leftBrowPath, yDelta: -peak, xScale: sym),
            rightBrowPath: shift(result.rightBrowPath, yDelta: -peak, xScale: sym)
        )
    }

    private func sliderRow(_ title: String, value: Binding<Double>) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title).font(.subheadline).foregroundStyle(AppTheme.ink)
                Spacer()
                Text("\(Int(value.wrappedValue))%")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.ink)
            }
            Slider(value: value, in: 0...100)
                .tint(AppTheme.pink)
        }
        .padding(.vertical, 4)
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppTheme.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func generateAI() async {
        guard let designId = workspace.designId else {
            errorText = "请先完成新建设计并添加照片。"
            return
        }
        generating = true
        errorText = nil
        statusText = "正在生成眉形方案…"
        defer { generating = false }

        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            var task = try await useCase.startAiGenerate(
                designId: designId,
                templateId: workspace.templateId,
                idempotencyKey: UUID().uuidString
            )
            // Vision-model generation can take longer than the old mock; poll up to ~3 minutes.
            for _ in 0..<180 {
                if ["succeeded", "failed", "cancelled"].contains(task.status) { break }
                try await Task.sleep(nanoseconds: 1_000_000_000)
                task = try await useCase.fetchTask(id: task.id)
            }
            if task.status == "succeeded" {
                workspace.aiResult = task.result
                if task.result?.isDemonstration == true {
                    statusText = "已生成示意眉形，仅供预览参考。"
                } else {
                    statusText = "预览已更新。"
                }
            } else if ["failed", "cancelled"].contains(task.status) {
                statusText = nil
                errorText = task.errorMessage ?? "生成没有完成，请稍后再试。"
            } else {
                statusText = nil
                errorText = "生成时间较长，请稍后重新进入查看结果。"
            }
        } catch {
            statusText = nil
            errorText = error.localizedDescription
        }
    }
}
