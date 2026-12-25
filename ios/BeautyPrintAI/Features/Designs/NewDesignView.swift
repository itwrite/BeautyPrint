import SwiftUI
import PhotosUI

struct NewDesignView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var preselectedCustomerId: Int? = nil
    var preselectedCustomerName: String? = nil

    @State private var customers: [CustomerDTO] = []
    @State private var selectedCustomerId: Int?
    @State private var selectedCustomerName: String?
    @State private var title = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var imageData: Data?
    @State private var errorText: String?
    @State private var busy = false
    @State private var createdDesignId: Int?
    @State private var navigateToDesign = false
    @State private var showCreateCustomer = false

    var body: some View {
        Form {
            Section("客户") {
                if let selectedCustomerName {
                    Text(selectedCustomerName)
                } else {
                    Text("请选择客户").foregroundStyle(.secondary)
                }
                if preselectedCustomerId == nil {
                    Picker("选择客户", selection: $selectedCustomerId) {
                        Text("未选择").tag(Optional<Int>.none)
                        ForEach(customers) { customer in
                            Text(customer.name).tag(Optional(customer.id))
                        }
                    }
                    .onChange(of: selectedCustomerId) { newValue in
                        selectedCustomerName = customers.first(where: { $0.id == newValue })?.name
                    }
                    Button("新增客户") { showCreateCustomer = true }
                }
            }

            Section("方案") {
                TextField("标题（可选）", text: $title)
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label(imageData == nil ? "选择照片" : "已选择照片", systemImage: "photo")
                }
                .onChange(of: pickerItem) { item in
                    Task {
                        if let item, let data = try? await item.loadTransferable(type: Data.self) {
                            imageData = data
                        }
                    }
                }
            }

            if let errorText {
                Section { Text(errorText).foregroundStyle(.red) }
            }

            Section {
                Button(busy ? "创建中…" : "创建设计") {
                    Task { await create() }
                }
                .disabled(busy || selectedCustomerId == nil || imageData == nil)

                Text("创建后进入设计记录页。眉形编辑器尚未接入，不会打开虚假编辑界面。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("新建设计")
        .background(
            NavigationLink(
                destination: Group {
                    if let createdDesignId {
                        DesignDetailView(designId: createdDesignId)
                    }
                },
                isActive: $navigateToDesign
            ) {
                EmptyView()
            }
            .hidden()
        )
        .sheet(isPresented: $showCreateCustomer) {
            NavigationStack {
                CustomerEditorView(mode: .create) { customer in
                    selectedCustomerId = customer.id
                    selectedCustomerName = customer.name
                    showCreateCustomer = false
                    Task { await loadCustomers() }
                }
            }
        }
        .task {
            if let preselectedCustomerId {
                selectedCustomerId = preselectedCustomerId
                selectedCustomerName = preselectedCustomerName
            }
            await loadCustomers()
        }
    }

    private func loadCustomers() async {
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            customers = try await useCase.listCustomers()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func create() async {
        guard let customerId = selectedCustomerId, let imageData else { return }
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let photo = try await useCase.uploadPhoto(customerId: customerId, jpegData: imageData)
            let designTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let design = try await useCase.createDesign(
                customerId: customerId,
                photoId: photo.id,
                title: designTitle.isEmpty ? "未命名设计" : designTitle
            )
            createdDesignId = design.id
            navigateToDesign = true
        } catch {
            errorText = error.localizedDescription
        }
    }
}
