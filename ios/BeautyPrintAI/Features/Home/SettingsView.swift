import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                APIAddressEditor()
                Section {
                    Button("退出登录", role: .destructive) {
                        environment.authStore.clear()
                        dismiss()
                    }
                }
                Section("说明") {
                    Text("主流程：新建设计（照片可选填客户）→ 眉形设计预览 → 打印。客户档案在底部「客户」页，不是必经步骤。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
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
