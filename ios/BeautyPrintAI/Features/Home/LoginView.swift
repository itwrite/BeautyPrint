import SwiftUI

struct APIAddressEditor: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var draft = ""
    @State private var message: String?
    @State private var failed = false

    var body: some View {
        Section("接口地址") {
            TextField("http://127.0.0.1:8000", text: $draft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Text("当前使用：\(environment.apiBaseURLString)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("模拟器用 127.0.0.1。真机请填这台 Mac 的局域网 IP。只填主机和端口时，会自动补上 /api/v1。")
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
                APIAddressEditor()
                Section("Laravel login") {
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    SecureField("Password", text: $password)
                }
                if let errorText {
                    Text(errorText).foregroundStyle(.red)
                }
                Button(busy ? "Signing in…" : "Sign in") {
                    Task { await signIn() }
                }
                .disabled(busy)
            }
            .navigationTitle("BeautyPrint AI")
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
