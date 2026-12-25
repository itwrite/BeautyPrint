import SwiftUI

struct CustomerDetailView: View {
    @EnvironmentObject private var environment: AppEnvironment

    let customerId: Int

    @State private var customer: CustomerDTO?
    @State private var errorText: String?
    @State private var busy = false
    @State private var showEdit = false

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
                    if photos.isEmpty {
                        Text("还没有照片").foregroundStyle(.secondary)
                    } else {
                        ForEach(photos) { photo in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(photo.originalFilename ?? "照片 #\(photo.id)")
                                Text(photoMeta(photo))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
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

    private func load() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            customer = try await useCase.getCustomer(id: customerId)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
