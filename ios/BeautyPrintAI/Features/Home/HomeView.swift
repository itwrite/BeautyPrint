import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var recentDesigns: [DesignDTO] = []
    @State private var errorText: String?
    @State private var busy = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        NewDesignView()
                    } label: {
                        Label("新建设计", systemImage: "plus.circle.fill")
                    }
                    NavigationLink {
                        CustomerListView()
                    } label: {
                        Label("客户档案", systemImage: "person.2.fill")
                    }
                }

                Section("最近设计") {
                    if busy && recentDesigns.isEmpty {
                        Text("加载中…")
                            .foregroundStyle(.secondary)
                    } else if recentDesigns.isEmpty {
                        Text("还没有设计。可以从「新建设计」或客户详情开始。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(recentDesigns) { design in
                            NavigationLink {
                                DesignDetailView(designId: design.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(design.title?.isEmpty == false ? design.title! : "未命名设计")
                                        .font(.headline)
                                    Text(designSubtitle(design))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if let errorText {
                    Section {
                        Text(errorText).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("BeautyPrint")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("设置") { showSettings = true }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .refreshable { await loadRecent() }
            .task { await loadRecent() }
        }
    }

    private func designSubtitle(_ design: DesignDTO) -> String {
        let customer = design.customerName ?? "客户 #\(design.customerId)"
        return "\(customer) · \(design.status)"
    }

    private func loadRecent() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            recentDesigns = try await useCase.listDesigns(limit: 20)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
