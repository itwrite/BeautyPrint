import SwiftUI

struct CustomerListView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var customers: [CustomerDTO] = []
    @State private var searchText = ""
    @State private var errorText: String?
    @State private var busy = false
    @State private var showCreate = false

    var body: some View {
        List {
            if let errorText {
                Section {
                    Text(errorText).foregroundStyle(.red)
                }
            }

            Section {
                if busy && customers.isEmpty {
                    Text("加载中…").foregroundStyle(.secondary)
                } else if customers.isEmpty {
                    Text("还没有客户，点右上角新增。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(customers) { customer in
                        NavigationLink {
                            CustomerDetailView(customerId: customer.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(customer.name).font(.headline)
                                if let phone = customer.phone, !phone.isEmpty {
                                    Text(phone)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("客户")
        .searchable(text: $searchText, prompt: "搜索姓名或手机")
        .onChange(of: searchText) { _ in
            Task { await load() }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showCreate = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showCreate) {
            NavigationStack {
                CustomerEditorView(mode: .create) { _ in
                    showCreate = false
                    Task { await load() }
                }
            }
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            customers = try await useCase.listCustomers(query: searchText)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
