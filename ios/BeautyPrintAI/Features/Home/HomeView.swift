import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @EnvironmentObject private var workspace: DesignWorkspace
    @Binding var showSettings: Bool

    @State private var recentDesigns: [DesignDTO] = []
    @State private var errorText: String?
    @State private var busy = false
    @State private var showCreate = false
    @State private var openingId: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                VStack(alignment: .leading, spacing: 18) {
                    Text("专业纹绣设计工作台")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.muted)
                    Text("让每一次设计，都更精准。")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(AppTheme.ink)
                        .padding(.bottom, 4)

                    heroCard
                    sectionHead(title: "快捷功能", trailing: "全部功能")
                    shortcuts
                    sectionHead(title: "最近设计", trailing: "查看全部")
                    recentList
                    if let errorText {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
        .sheet(isPresented: $showCreate) {
            NavigationStack {
                CreateDesignView(isPresented: $showCreate)
            }
        }
        .refreshable { await loadRecent() }
        .task { await loadRecent() }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 0) {
                Text("BeautyPrint")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(AppTheme.ink)
                Text(" AI")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(AppTheme.pink)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Text("BP")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color(red: 0.53, green: 0.36, blue: 0.35))
                    .frame(width: 36, height: 36)
                    .background(Color(red: 0.92, green: 0.84, blue: 0.82))
                    .clipShape(Circle())
            }
            .accessibilityLabel("设置")
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 16)
    }

    private var heroCard: some View {
        ZStack(alignment: .leading) {
            LinearGradient(colors: [AppTheme.heroStart, AppTheme.heroEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle()
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                .frame(width: 180, height: 180)
                .offset(x: 160, y: 30)
            VStack(alignment: .leading, spacing: 10) {
                Text("BEAUTY DESIGN STUDIO")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.76))
                Text("从真人照片到\n专属眉形设计")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
                    .lineSpacing(2)
                Button {
                    workspace.resetForNewDesign()
                    showCreate = true
                } label: {
                    Text("开始新设计　→")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.heroStart)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .padding(.top, 4)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, minHeight: 166, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func sectionHead(title: String, trailing: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppTheme.ink)
            Spacer()
            Text("\(trailing)　›")
                .font(.caption)
                .foregroundStyle(AppTheme.pink)
        }
        .padding(.top, 18)
        .padding(.bottom, 8)
    }

    private var shortcuts: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 11) {
            shortcutCard(icon: "plus", title: "新建设计", subtitle: "拍照或导入客户照片") {
                workspace.resetForNewDesign()
                showCreate = true
            }
            shortcutCard(icon: "person.2", title: "客户档案", subtitle: "管理客户与历史方案") {
                workspace.selectedTab = .customers
            }
            shortcutCard(icon: "sparkles", title: "眉形设计", subtitle: "模板与个性化编辑") {
                workspace.selectedTab = .design
            }
            shortcutCard(icon: "printer", title: "专业打印", subtitle: "尺寸校准与输出") {
                workspace.selectedTab = .print
            }
        }
    }

    private func shortcutCard(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(red: 0.61, green: 0.40, blue: 0.39))
                    .frame(width: 34, height: 34)
                    .background(AppTheme.pinkTint)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.ink)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(AppTheme.muted)
                    .multilineTextAlignment(.leading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(AppTheme.card)
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(AppTheme.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 17))
        }
        .buttonStyle(.plain)
    }

    private var recentList: some View {
        Group {
            if busy && recentDesigns.isEmpty {
                ProgressView().frame(maxWidth: .infinity).padding()
            } else if recentDesigns.isEmpty {
                Text("还没有设计。点「开始新设计」拍一张或导入照片。")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.muted)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                VStack(spacing: 10) {
                    ForEach(recentDesigns) { design in
                        Button {
                            Task { await openDesign(design) }
                        } label: {
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(LinearGradient(colors: [Color(red: 0.91, green: 0.84, blue: 0.81), Color(red: 0.73, green: 0.58, blue: 0.56)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 66, height: 66)
                                    .overlay {
                                        Image(systemName: "sparkles")
                                            .foregroundStyle(.white)
                                    }
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(recentTitle(design))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppTheme.ink)
                                    Text(recentSubtitle(design))
                                        .font(.caption2)
                                        .foregroundStyle(AppTheme.muted)
                                }
                                Spacer()
                                Text(design.statusLabel)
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
                        .disabled(openingId == design.id)
                    }
                }
            }
        }
    }

    private func recentTitle(_ design: DesignDTO) -> String {
        if let name = design.customerName, !name.isEmpty {
            return "\(name) · \(design.displayTitle)"
        }
        return design.displayTitle
    }

    private func recentSubtitle(_ design: DesignDTO) -> String {
        let time = design.updatedAt ?? design.createdAt ?? ""
        return time.isEmpty ? design.statusLabel : "\(time) · \(design.statusLabel)"
    }

    private func loadRecent() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            recentDesigns = try await CatalogUseCase(api: environment.apiClient).listDesigns(limit: 20)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func openDesign(_ design: DesignDTO) async {
        openingId = design.id
        defer { openingId = nil }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let detail = try await useCase.getDesign(id: design.id)
            var image: UIImage?
            if let photoId = detail.customerPhotoId {
                let data = try await useCase.downloadPhoto(id: photoId)
                image = UIImage(data: data)
            }
            workspace.applyLoadedDesign(
                designId: detail.id,
                title: detail.title,
                photo: image,
                photoId: detail.customerPhotoId,
                aiResult: detail.latestAiResult
            )
            if let name = detail.customerName {
                workspace.customerName = name
            }
            workspace.selectedTab = .design
        } catch {
            errorText = error.localizedDescription
        }
    }
}
