import SwiftUI
import UIKit

/// Prototype「新建设计」: optional customer fields + photo, then continue to design tab.
struct CreateDesignView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var workspace: DesignWorkspace
    @Binding var isPresented: Bool

    @State private var customerName: String = ""
    @State private var notes: String = ""
    @State private var showCapture = false
    @State private var captured: CapturedPhoto?
    @State private var busy = false
    @State private var errorText: String?
    @State private var consentOK = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                panel {
                    Text("客户信息")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 8)
                    TextField("客户姓名 / 编号", text: $customerName)
                        .padding(12)
                        .background(Color(red: 0.99, green: 0.98, blue: 0.98))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(AppTheme.line))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                    TextField("备注（选填）", text: $notes)
                        .padding(12)
                        .background(Color(red: 0.99, green: 0.98, blue: 0.98))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(AppTheme.line))
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .padding(.top, 10)
                    Text("可不填。填写姓名时会保存到客户档案，但不强制先建档。")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.top, 8)
                }

                panel {
                    Text("客户正面照片")
                        .font(.caption)
                        .foregroundStyle(AppTheme.muted)
                        .padding(.bottom, 8)

                    ZStack {
                        LinearGradient(
                            colors: [Color(red: 0.85, green: 0.77, blue: 0.73), Color(red: 0.62, green: 0.49, blue: 0.45)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        if let captured {
                            Image(uiImage: captured.image)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Text("尚未添加照片")
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .frame(height: 270)
                    .clipShape(RoundedRectangle(cornerRadius: 17))
                    .clipped()

                    Toggle(isOn: $consentOK) {
                        Text("已取得拍照授权")
                            .font(.subheadline)
                    }
                    .tint(AppTheme.pink)
                    .padding(.top, 10)

                    Button {
                        guard consentOK else {
                            errorText = "请先确认已取得拍照授权。"
                            return
                        }
                        errorText = nil
                        showCapture = true
                    } label: {
                        Text("拍摄 / 从相册导入")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppTheme.pink)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                    }
                    .padding(.top, 8)

                    Text("请使用光线均匀、正面、无遮挡的照片。上传前应取得客户授权。")
                        .font(.caption2)
                        .foregroundStyle(Color(red: 0.55, green: 0.47, blue: 0.44))
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(red: 0.97, green: 0.94, blue: 0.93))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(.top, 10)
                }

                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    Task { await continueToDesign() }
                } label: {
                    HStack {
                        if busy { ProgressView().tint(.white) }
                        Text(busy ? "创建中…" : "下一步：眉形设计")
                            .font(.subheadline.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(captured == nil || busy ? AppTheme.pink.opacity(0.5) : AppTheme.pink)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                }
                .disabled(captured == nil || busy)
            }
            .padding(18)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("新建设计")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("关闭") { isPresented = false }
            }
        }
        .fullScreenCover(isPresented: $showCapture) {
            PhotoCaptureFlowView(
                preconfirmedConsent: true,
                onCancel: { showCapture = false },
                onComplete: { photo in
                    captured = photo
                    showCapture = false
                }
            )
        }
        .onAppear {
            customerName = workspace.customerName
            notes = workspace.notes
            if let image = workspace.photo {
                // Keep existing workspace photo preview if returning.
                _ = image
            }
        }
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

    private func continueToDesign() async {
        guard let captured else { return }
        busy = true
        errorText = nil
        defer { busy = false }

        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            var customerId: Int?
            let name = customerName.trimmingCharacters(in: .whitespacesAndNewlines)
            let noteText = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                let customer = try await useCase.createCustomer(
                    name: name,
                    phone: nil,
                    notes: noteText.isEmpty ? nil : noteText
                )
                customerId = customer.id
            }

            let photo = try await useCase.uploadPhoto(jpegData: captured.jpegData, customerId: customerId)
            LocalPhotoDraftStore.markUploaded(id: captured.draft.id, photoId: photo.id)

            let title: String
            if !name.isEmpty {
                title = "\(name) · 自然眉设计"
            } else {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "zh_CN")
                formatter.dateFormat = "M月d日 HH:mm"
                title = "方案 \(formatter.string(from: Date()))"
            }

            let design = try await useCase.createDesign(
                photoId: photo.id,
                title: title,
                customerId: customerId
            )

            workspace.customerName = name
            workspace.notes = noteText
            workspace.photo = captured.image
            workspace.photoId = photo.id
            workspace.designId = design.id
            workspace.designTitle = title
            workspace.aiResult = nil
            workspace.selectedTemplate = "自然眉"
            isPresented = false
            workspace.selectedTab = .design
        } catch {
            errorText = error.localizedDescription
        }
    }
}
