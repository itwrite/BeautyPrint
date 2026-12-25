import SwiftUI
import UIKit

struct CustomerDetailView: View {
    @EnvironmentObject private var environment: AppEnvironment

    let customerId: Int

    @State private var customer: CustomerDTO?
    @State private var errorText: String?
    @State private var busy = false
    @State private var showEdit = false
    @State private var showCapture = false
    @State private var uploadingPhoto = false
    @State private var localDrafts: [LocalPhotoDraft] = []

    var body: some View {
        List {
            if let errorText {
                Section { Text(errorText).foregroundStyle(.red) }
            }

            if let customer {
                Section("基本信息") {
                    LabeledContent("姓名", value: customer.name)
                    LabeledContent("手机", value: phoneText(customer.phone))
                    if let notes = customer.notes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("备注").font(.footnote).foregroundStyle(.secondary)
                            Text(notes)
                        }
                    }
                }

                Section("照片") {
                    let photos = customer.photos ?? []
                    if photos.isEmpty && localDrafts.isEmpty {
                        Text("还没有照片").foregroundStyle(.secondary)
                    }
                    ForEach(photos) { photo in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(photo.originalFilename ?? "照片 #\(photo.id)")
                            Text(photoMeta(photo))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ForEach(localDrafts.filter { $0.uploadedPhotoId == nil }) { draft in
                        HStack(alignment: .top, spacing: 12) {
                            if let data = LocalPhotoDraftStore.jpegData(for: draft),
                               let image = UIImage(data: data) {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 56, height: 72)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("本地草稿（未上传）")
                                Text("\(draft.source) · \(draft.id.prefix(8))")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button {
                        showCapture = true
                    } label: {
                        Label(uploadingPhoto ? "上传中…" : "添加照片", systemImage: "camera.fill")
                    }
                    .disabled(uploadingPhoto)
                }

                Section("历史设计") {
                    let designs = customer.designs ?? []
                    if designs.isEmpty {
                        Text("还没有设计").foregroundStyle(.secondary)
                    } else {
                        ForEach(designs) { design in
                            NavigationLink {
                                DesignDetailView(designId: design.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(design.title?.isEmpty == false ? design.title! : "未命名设计")
                                    Text(design.status)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section {
                    NavigationLink {
                        NewDesignView(preselectedCustomerId: customer.id, preselectedCustomerName: customer.name)
                    } label: {
                        Label("创建方案", systemImage: "plus.circle")
                    }
                }
            } else if busy {
                Section { Text("加载中…").foregroundStyle(.secondary) }
            }
        }
        .navigationTitle(customer?.name ?? "客户详情")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("编辑") { showEdit = true }
                    .disabled(customer == nil)
            }
        }
        .sheet(isPresented: $showEdit) {
            if let customer {
                NavigationStack {
                    CustomerEditorView(mode: .edit(customer)) { _ in
                        showEdit = false
                        Task { await load() }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showCapture) {
            PhotoCaptureFlowView(
                customerId: customerId,
                onCancel: { showCapture = false },
                onComplete: { photo in
                    showCapture = false
                    Task { await uploadCaptured(photo) }
                }
            )
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private func phoneText(_ phone: String?) -> String {
        guard let phone, !phone.isEmpty else { return "未填写" }
        return phone
    }

    private func photoMeta(_ photo: PhotoDTO) -> String {
        let w = photo.widthPx.map(String.init) ?? "?"
        let h = photo.heightPx.map(String.init) ?? "?"
        return "\(w)×\(h) · id \(photo.id)"
    }

    private func refreshLocalDrafts() {
        localDrafts = LocalPhotoDraftStore.loadAll().filter { $0.customerId == customerId }
    }

    private func load() async {
        busy = true
        errorText = nil
        defer { busy = false }
        refreshLocalDrafts()
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            customer = try await useCase.getCustomer(id: customerId)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func uploadCaptured(_ captured: CapturedPhoto) async {
        uploadingPhoto = true
        errorText = nil
        defer { uploadingPhoto = false }
        refreshLocalDrafts()
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let photo = try await useCase.uploadPhoto(customerId: customerId, jpegData: captured.jpegData)
            LocalPhotoDraftStore.markUploaded(id: captured.draft.id, photoId: photo.id)
            await load()
        } catch {
            errorText = "照片已保存为本地草稿，但上传失败：\(error.localizedDescription)"
            refreshLocalDrafts()
        }
    }
}
