import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                APIAddressEditor()

                Section("开发验证") {
                    NavigationLink {
                        MinimalLoopView()
                    } label: {
                        Text("最小闭环 Loop")
                    }
                    Text("Loop 只用于验证上传与 AI 任务链路，不是产品首页。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button("退出登录", role: .destructive) {
                        environment.authStore.clear()
                        dismiss()
                    }
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
