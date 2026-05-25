import SwiftUI

private enum AppTab: Int, CaseIterable {
    case today
    case decks
    case create
    case progress
    case settings

    var next: AppTab {
        AppTab(rawValue: min(rawValue + 1, Self.allCases.count - 1)) ?? self
    }

    var previous: AppTab {
        AppTab(rawValue: max(rawValue - 1, 0)) ?? self
    }
}

struct AppRootView: View {
    @StateObject private var store = StudyDeckStore()
    @State private var selectedTab: AppTab = .today
    @AppStorage("study_haptics_enabled") private var hapticsEnabled = true
    @AppStorage("study_swipe_tabs_enabled") private var swipeTabsEnabled = true
    @AppStorage("study_onboarding_completed") private var onboardingCompleted = false
    @State private var showOnboarding = false

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(AppTab.today)

            DecksView()
                .tabItem { Label("Decks", systemImage: "square.stack.3d.up.fill") }
                .tag(AppTab.decks)

            CreateDeckView()
                .tabItem { Label("Create", systemImage: "wand.and.stars") }
                .tag(AppTab.create)

            StudyProgressView()
                .tabItem { Label("Progress", systemImage: "chart.xyaxis.line") }
                .tag(AppTab.progress)

            SettingsView(
                hapticsEnabled: $hapticsEnabled,
                swipeTabsEnabled: $swipeTabsEnabled,
                resetOnboarding: { onboardingCompleted = false }
            )
            .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
            .tag(AppTab.settings)
        }
        .environmentObject(store)
        .tint(StudyTheme.primary)
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
        .animation(.snappy(duration: 0.28), value: selectedTab)
        .highPriorityGesture(
            DragGesture(minimumDistance: 34, coordinateSpace: .local)
                .onEnded { value in
                    guard swipeTabsEnabled else { return }
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    guard abs(value.translation.width) > 64 else { return }
                    let target = value.translation.width < 0 ? selectedTab.next : selectedTab.previous
                    guard target != selectedTab else { return }
                    selectedTab = target
                    StudyHaptics.selection()
                }
        )
        .onAppear {
            showOnboarding = !onboardingCompleted
        }
        .onChange(of: onboardingCompleted) {
            showOnboarding = !onboardingCompleted
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView {
                onboardingCompleted = true
                showOnboarding = false
                StudyHaptics.success()
            }
        }
    }
}
