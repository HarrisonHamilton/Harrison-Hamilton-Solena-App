import SwiftUI
import SwiftData
import CoreHaptics

struct NewTabRootView: View {
    @State private var selection: Int = 2
    @AppStorage("showTabBarPreference") private var showTabBar: Bool = false
    @State private var showBreathingMenuSheet: Bool = false
    @State private var showGroundingSheet: Bool = false
    @State private var showQuickCalmSheet: Bool = false
    
    var body: some View {
        ZStack {
            if showTabBar {
                TabView(selection: $selection) {
                    NavigationStack {
                        NewCalmMenuView(
                            onSelectBreathing: { showBreathingMenuSheet = true },
                            onSelectGrounding: { showGroundingSheet = true },
                            onSelectQuickCalm: { showQuickCalmSheet = true }
                        )
                    }
                    .tabItem { Label("Calm", systemImage: "leaf") }
                    .tag(0)
                    NewJournalView()
                        .tabItem { Label("Journal", systemImage: "book") }
                        .tag(1)
                    NavigationStack { NewOrbHomeView(ventText: nil) }
                        .tabItem { Label("Orb", systemImage: "circle.grid.3x3.fill") }
                        .tag(2)
                    NewInsightsView()
                        .tabItem { Label("Insights", systemImage: "chart.bar") }
                        .tag(3)
                    NavigationStack { NewSettingsView() }
                        .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                        .tag(4)
                }
                .toolbar(.visible, for: .tabBar)
            } else {
                Group {
                    switch selection {
                    case 0: NavigationStack {
                        NewCalmMenuView(
                            onSelectBreathing: { showBreathingMenuSheet = true },
                            onSelectGrounding: { showGroundingSheet = true },
                            onSelectQuickCalm: { showQuickCalmSheet = true }
                        )
                    }
                    case 1: NewJournalView()
                    case 2: NavigationStack { NewOrbHomeView(ventText: nil) }
                    case 3: NewInsightsView()
                    case 4: NavigationStack { NewSettingsView() }
                    default: NavigationStack { NewOrbHomeView(ventText: nil) }
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("SwitchToOrbTab"))) { _ in
            selection = 2
        }
        .onReceive(NotificationCenter.default.publisher(for: .switchToCalmTab)) { _ in selection = 0 }
        .onReceive(NotificationCenter.default.publisher(for: .switchToJournalTab)) { _ in selection = 1 }
        .onReceive(NotificationCenter.default.publisher(for: .switchToInsightsTab)) { _ in selection = 3 }
        .onReceive(NotificationCenter.default.publisher(for: .switchToSettingsTab)) { _ in selection = 4 }
        .onReceive(NotificationCenter.default.publisher(for: .switchToPanicTab)) { _ in selection = 2 }
        .onChange(of: selection) { _, _ in
            let gen = UIImpactFeedbackGenerator(style: .medium)
            gen.impactOccurred()
        }
        .environment(\.solenaTabBarVisibleFlag, showTabBar)
        .environment(\.toggleTabBarVisibility, {
            showTabBar.toggle()
        })
        .environment(\.showTabBar, {
            showTabBar = true
        })
        .environment(\.hideTabBar, {
            showTabBar = false
        })
        .sheet(isPresented: $showBreathingMenuSheet) { NavigationStack { NewBreathingOptionsMenu() } }
        .sheet(isPresented: $showGroundingSheet) { NavigationStack { NewGroundingView() } }
        .sheet(isPresented: $showQuickCalmSheet) { NavigationStack { NewQuickCalmView() } }
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: NewCheckInEntry.self, configurations: config)
    NewTabRootView().modelContainer(container)
}
