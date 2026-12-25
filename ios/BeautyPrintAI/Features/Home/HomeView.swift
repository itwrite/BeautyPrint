import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var environment: AppEnvironment

    @State private var recentDesigns: [DesignDTO] = []
    @State private var errorText: String?
    @State private var busy = false
    @State private var creating = false
    @State private var showSettings = false
    @State private var showCapture = false
    @State private var previewRoute: PreviewRoute?
    @State private var createError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    startCard
                    recentSection
                    if let errorText {
                        Text(errorText)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("BeautyPrint")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("设置")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .fullScreenCover(isPresented: $showCapture) {
                PhotoCaptureFlowView(
                    onCancel: { showCapture = false },
                    onComplete: { photo in
                        showCapture = false
                        Task { await createFromPhoto(photo) }
                    }
                )
            }
            .background(
                NavigationLink(
                    destination: Group {
                        if let previewRoute {
                            DesignPreviewView(
                                designId: previewRoute.designId,
                                initialImage: previewRoute.image
                            )
                        }
                    },
                    isActive: Binding(
                        get: { previewRoute != nil },
                        set: { if !$0 { previewRoute = nil } }
                    )
                ) {
                    EmptyView()
                }
                .hidden()
            )
            .overlay {
                if creating {
                    ZStack {
                        Color.black.opacity(0.25).ignoresSafeArea()
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("正在创建方案…")
                                .font(.subheadline)
                        }
                        .padding(24)
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            .alert("创建失败", isPresented: Binding(
                get: { createError != nil },
                set: { if !$0 { createError = nil } }
            )) {
                Button("好的", role: .cancel) { createError = nil }
            } message: {
                Text(createError ?? "")
            }
            .refreshable { await loadRecent() }
            .task { await loadRecent() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("拍一张脸，预览眉形")
                .font(.title2.bold())
            Text("适合给顾客看效果；门店需要时再用系统打印。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var startCard: some View {
        VStack(spacing: 16) {
            Button {
                showCapture = true
            } label: {
                Label("开始设计", systemImage: "camera.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            HStack(spacing: 16) {
                Label("拍照或相册", systemImage: "photo.on.rectangle")
                Label("预览效果", systemImage: "eye")
                Label("需要时打印", systemImage: "printer")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近方案")
                .font(.headline)

            if busy && recentDesigns.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            } else if recentDesigns.isEmpty {
                Text("还没有方案。点上面的「开始设计」拍一张或从相册导入。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(recentDesigns) { design in
                        Button {
                            previewRoute = PreviewRoute(designId: design.id, image: nil)
                        } label: {
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.brown.opacity(0.15))
                                    .frame(width: 52, height: 52)
                                    .overlay {
                                        Image(systemName: "face.smiling")
                                            .foregroundStyle(.brown)
                                    }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(design.displayTitle)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(design.statusLabel)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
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

    private func createFromPhoto(_ captured: CapturedPhoto) async {
        creating = true
        createError = nil
        defer { creating = false }
        do {
            let useCase = CatalogUseCase(api: environment.apiClient)
            let photo = try await useCase.uploadPhoto(jpegData: captured.jpegData)
            LocalPhotoDraftStore.markUploaded(id: captured.draft.id, photoId: photo.id)
            let design = try await useCase.createDesign(
                photoId: photo.id,
                title: "方案 (Self.shortStamp())"
            )
            await loadRecent()
            previewRoute = PreviewRoute(designId: design.id, image: captured.image)
        } catch {
            createError = error.localizedDescription
        }
    }

    private static func shortStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: Date())
    }
}

private struct PreviewRoute: Hashable {
    let designId: Int
    let image: UIImage?

    static func == (lhs: PreviewRoute, rhs: PreviewRoute) -> Bool {
        lhs.designId == rhs.designId
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(designId)
    }
}
