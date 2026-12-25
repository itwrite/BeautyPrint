import SwiftUI

@main
struct BeautyPrintAIApp: App {
    @StateObject private var environment = AppEnvironment()
    @StateObject private var workspace = DesignWorkspace()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(environment)
                .environmentObject(workspace)
        }
    }
}
