import SwiftUI

struct CustomerListView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var customers: [CustomerDTO] = []
    @State private var searchText = ""
    @State private var errorText: String?
    @State private var busy = false
    @State private var showCreate = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("客户档案")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AppTheme.ink)
                    .padding(.top, 8)

                TextField("搜索客户姓名或编号", text: $searchText)
                    .padding(12)
                    .background(AppTheme.card)
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(AppTheme.line))
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .onChange(of: searchText) { _ in
                        Task { await load() }
                    }

                if let errorText {
                    Text(errorText).font(.footnote).foregroundStyle(.red)
                }

                if busy && customers.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding()
                } else if customers.isEmpty {
                    Text("还没有客户。可在「新建设计」里选填姓名，或点右上角新增。")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.muted)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    VStack(spacing: 10) {
                        ForEach(customers) { customer in
                            NavigationLink {
                                CustomerDetailView(customerId: customer.id)
                            } label: {
                                HStack(spacing: 12) {
                                    Text(String(customer.name.prefix(1)))
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 66, height: 66)
                                        .background(
                                            LinearGradient(
                                                colors: [Color(red: 0.91, green: 0.84, blue: 0.81), Color(red: 0.73, green: 0.58, blue: 0.56)],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(customer.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(AppTheme.ink)
                                        Text(subtitle(for: customer))
                                            .font(.caption2)
                                            .foregroundStyle(AppTheme.muted)
                                    }
                                    Spacer()
                                    Text("查看")
                                        .font(.caption2)
                                        .foregroundStyle(Color(red: 0.60, green: 0.43, blue: 0.41))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(Color(red: 0.96, green: 0.93, blue: 0.92))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .padding(12)
                                .background(AppTheme.card)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .safeAreaInset(edge: .top) {
            HStack {
                Spacer()
                Button {
                    showCreate = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(AppTheme.pink)
                        .padding(10)
                        .background(AppTheme.card)
                        .clipShape(Circle())
                }
                .padding(.trailing, 18)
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

    private func subtitle(for customer: CustomerDTO) -> String {
        let designs = customer.designs?.count
        if let designs {
            return "\(designs) 次设计"
        }
        if let phone = customer.phone, !phone.isEmpty {
            return phone
        }
        return "点击查看详情"
    }

    private func load() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            customers = try await CatalogUseCase(api: environment.apiClient).listCustomers(query: searchText)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
