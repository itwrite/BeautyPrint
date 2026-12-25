import SwiftUI

struct APIAddressEditor: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var draft = ""
    @State private var message: String?
    @State private var failed = false

    var body: some View {
        Section("接口地址") {
            TextField("http://127.0.0.1:8010", text: $draft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Text("当前使用：\(environment.apiBaseURLString)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("模拟器用本机地址。真机请填这台 Mac 的局域网 IP。只填主机和端口时，会自动补上 /api/v1。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("保存接口地址") {
                save()
            }
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(failed ? .red : .secondary)
            }
        }
        .onAppear {
            if draft.isEmpty {
                draft = environment.apiBaseURLString
            }
        }
    }

    private func save() {
        if let error = environment.updateAPIBaseURL(draft) {
            failed = true
            message = error
            return
        }
        failed = false
        draft = environment.apiBaseURLString
        message = "已保存。如果地址有变化，需要重新登录。"
    }
}

struct LoginView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var email = "demo@beautyprint.local"
    @State private var password = "password"
    @State private var errorText: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 0) {
                            Text("BeautyPrint").font(.title3.weight(.bold))
                            Text(" AI").font(.title3.weight(.bold)).foregroundStyle(AppTheme.pink)
                        }
                        Text("专业纹绣设计工作台")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                APIAddressEditor()
                Section("账号") {
                    TextField("邮箱", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    SecureField("密码", text: $password)
                }
                if let errorText {
                    Text(errorText).foregroundStyle(.red)
                }
                Button(busy ? "登录中…" : "登录") {
                    Task { await signIn() }
                }
                .disabled(busy)
            }
            .navigationBarHidden(true)
        }
    }

    private func signIn() async {
        busy = true
        errorText = nil
        defer { busy = false }
        do {
            let useCase = MinimalLoopUseCase(api: environment.apiClient)
            let result = try await useCase.login(email: email, password: password)
            environment.authStore.save(token: result.token)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
