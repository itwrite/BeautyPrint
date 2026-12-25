import SwiftUI

struct PhotoSourcePickerView: View {
    @Binding var consentConfirmed: Bool
    var errorText: String?
    var onCamera: () -> Void
    var onLibrary: () -> Void

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $consentConfirmed) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("已取得客户拍照授权")
                        Text("采集前须由纹绣师确认客户同意拍摄或使用其照片。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("选择来源") {
                Button {
                    onCamera()
                } label: {
                    Label("拍摄", systemImage: "camera.fill")
                }
                .disabled(!consentConfirmed)

                Button {
                    onLibrary()
                } label: {
                    Label("从相册导入", systemImage: "photo.on.rectangle")
                }
                .disabled(!consentConfirmed)
            }

            if let errorText {
                Section {
                    Text(errorText).foregroundStyle(.red)
                }
            }

            Section {
                Text("相机权限被拒绝时，仍可使用相册导入。人脸关键点与自动质量评分尚未接入。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
