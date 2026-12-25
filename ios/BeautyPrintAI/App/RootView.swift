import SwiftUI

struct RootView: View {
    @EnvironmentObject private var environment: AppEnvironment

    var body: some View {
        Group {
            if environment.authStore.token == nil {
                LoginView()
            } else {
                MinimalLoopView()
            }
        }
    }
}
