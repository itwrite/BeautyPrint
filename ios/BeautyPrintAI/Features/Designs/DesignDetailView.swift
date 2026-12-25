import SwiftUI

struct DesignDetailView: View {
    @EnvironmentObject private var environment: AppEnvironment

    let designId: Int

    @State private var design: DesignDTO?
    @State private var errorText: String?
    @State private var busy = false
    @State private var aiLog: String?

    var body: some View {
        List {
            if let errorText {
                Section { Text(errorText).foregroundStyle(.red) }
            }

            if let design {
                Section("设计记录") {
                    LabeledContent("标题", value: design.title?.isEmpty == false ? design.title! : "未命名设计")
                    LabeledContent("状态", value: design.status)
                    LabeledContent("客户", value: design.customerName ?? "#\(design.customerId)")
                    LabeledContent("照片", value: design.customerPhotoId.map { "#\($0)" } ?? "无")
                    if let revision = design.currentRevision {
                        LabeledContent("版本", value: "\(revision)")
                    }
                    if let createdAt = design.createdAt {
                        LabeledContent("创建时间", value: createdAt)
                    }
                }

                Section {
                    Text("眉形编辑器、真人预览、SVG/PDF 和打印尚未接入。这里只显示设计记录。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("AI 任务") {
                    Button(busy ? "处理中…" : "创建 AI 眉形任务") {
                        Task { await runAI(designId: design.id) }
                    }
                    .disabled(busy)
                    if let aiLog {
                        Text(aiLog)
                            .font(.system(.footnote, design: .monospaced))
                    }
                }
            } else if busy {
                Section { Text("加载中…").foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("设计详情")
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            design = try await useCase.getDesign(id: designId)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func runAI(designId: Int) async {
        busy = true
        aiLog = "创建任务…"
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            var task = try await useCase.startAiGenerate(designId: designId, idempotencyKey: UUID().uuidString)
            aiLog = "task=\(task.id) status=\(task.status)"
            for _ in 0..<40 {
                if task.status == "succeeded" || task.status == "failed" || task.status == "cancelled" {
                    break
                }
                try await Task.sleep(nanoseconds: 500_000_000)
                task = try await useCase.fetchTask(id: task.id)
                aiLog = "task=\(task.id) status=\(task.status)"
            }
            if task.status == "succeeded" {
                let mock = task.result?.isMock == true
                var lines = "完成 status=succeeded provider=\(task.result?.provider ?? "?")"
                if mock {
                    lines += "\n结果来自 MockProvider，不是真实 AI。"
                }
                aiLog = lines
            } else {
                aiLog = "结束 status=\(task.status) error=\(task.errorMessage ?? "-")"
            }
            design = try await useCase.getDesign(id: designId)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
