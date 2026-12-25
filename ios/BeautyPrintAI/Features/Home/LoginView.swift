import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var environment: AppEnvironment
    @State private var email = "demo@beautyprint.local"
    @State private var password = "password"
    @State private var errorText: String?
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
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
