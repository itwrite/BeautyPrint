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
                    Text("主流程是拍照或导入 → 预览眉形 → 需要时打印。客户档案不是必经步骤。")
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
