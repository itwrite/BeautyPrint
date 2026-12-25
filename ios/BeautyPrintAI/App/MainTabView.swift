import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var workspace: DesignWorkspace
    @State private var showSettings = false

    var body: some View {
        TabView(selection: $workspace.selectedTab) {
            NavigationStack {
                HomeView(showSettings: $showSettings)
            }
            .tabItem { Label("首页", systemImage: "house.fill") }
            .tag(AppTab.home)

            NavigationStack {
                CustomerListView()
            }
            .tabItem { Label("客户", systemImage: "person.2.fill") }
            .tag(AppTab.customers)

            NavigationStack {
                BrowDesignStudioView()
            }
            .tabItem { Label("设计", systemImage: "sparkles") }
            .tag(AppTab.design)

            NavigationStack {
                PrintSettingsView()
            }
            .tabItem { Label("打印", systemImage: "printer.fill") }
            .tag(AppTab.print)
        }
        .accentColor(AppTheme.pink)
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }
}
