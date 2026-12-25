import SwiftUI
import UIKit

/// Optional entry that still accepts a preselected customer, but never requires one.
struct NewDesignView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var preselectedCustomerId: Int? = nil
    var preselectedCustomerName: String? = nil

    @State private var title = ""
    @State private var captured: CapturedPhoto?
    @State private var errorText: String?
    @State private var busy = false
    @State private var createdDesignId: Int?
    @State private var navigateToDesign = false
    @State private var showCapture = false

    var body: some View {
        Form {
            if let preselectedCustomerName {
                Section("备注") {
                    Text("关联客户：\(preselectedCustomerName)")
                        .foregroundStyle(.secondary)
                }
            }

            Section("照片") {
                if let captured {
                    Image(uiImage: captured.image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Button("重新采集") { showCapture = true }
                } else {
                    Button {
                        showCapture = true
                    } label: {
                        Label("拍摄或导入照片", systemImage: "camera.fill")
                    }
                }
            }

            Section("方案") {
                TextField("标题（可选）", text: $title)
            }

            if let errorText {
                Section { Text(errorText).foregroundStyle(.red) }
            }

            Section {
                Button(busy ? "创建中…" : "创建方案") {
                    Task { await create() }
                }
                .disabled(busy || captured == nil)
            }
        }
        .navigationTitle("新建设计")
        .background(
            NavigationLink(
                destination: Group {
                    if let createdDesignId {
                        DesignPreviewView(designId: createdDesignId, initialImage: captured?.image)
                    }
                },
                isActive: $navigateToDesign
            ) {
                EmptyView()
            }
            .hidden()
        )
        .fullScreenCover(isPresented: $showCapture) {
            PhotoCaptureFlowView(
                customerId: preselectedCustomerId,
                onCancel: { showCapture = false },
                onComplete: { photo in
                    captured = photo
                    showCapture = false
                }
            )
        }
    }

    private func create() async {
        guard let captured else { return }
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let photo = try await useCase.uploadPhoto(
                jpegData: captured.jpegData,
                customerId: preselectedCustomerId
            )
            LocalPhotoDraftStore.markUploaded(id: captured.draft.id, photoId: photo.id)
            let designTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let design = try await useCase.createDesign(
                photoId: photo.id,
                title: designTitle.isEmpty ? "未命名方案" : designTitle,
                customerId: preselectedCustomerId
            )
            createdDesignId = design.id
            navigateToDesign = true
        } catch {
            errorText = error.localizedDescription
        }
    }
}
