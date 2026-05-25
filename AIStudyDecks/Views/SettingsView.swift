import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: StudyDeckStore
    @Binding var hapticsEnabled: Bool
    @Binding var swipeTabsEnabled: Bool
    let resetOnboarding: () -> Void
    @AppStorage("study_auto_shuffle_choices") private var autoShuffleChoices = true
    @AppStorage("study_show_exam_recommendation") private var showExamRecommendation = true

    @State private var showResetProgressConfirm = false
    @State private var showDeleteDecksConfirm = false
    @State private var showRestoreSamplesConfirm = false

    var body: some View {
        NavigationStack {
            ZStack {
                StudyBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        LiquidHero(
                            title: "Settings",
                            subtitle: "Tune interaction, feedback, and app behavior.",
                            icon: "slider.horizontal.3",
                            tint: StudyTheme.primary
                        )

                        VStack(alignment: .leading, spacing: 14) {
                            Toggle(isOn: $hapticsEnabled) {
                                Label("Haptics", systemImage: "iphone.radiowaves.left.and.right")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .tint(StudyTheme.primary)
                            .onChange(of: hapticsEnabled) {
                                StudyHaptics.selection()
                            }

                            Toggle(isOn: $swipeTabsEnabled) {
                                Label("Swipe Between Tabs", systemImage: "rectangle.3.group")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .tint(StudyTheme.accent)
                            .onChange(of: swipeTabsEnabled) {
                                StudyHaptics.selection()
                            }

                            Toggle(isOn: $autoShuffleChoices) {
                                Label("Shuffle MCQ Choices", systemImage: "shuffle")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .tint(StudyTheme.primary)
                            .onChange(of: autoShuffleChoices) {
                                StudyHaptics.selection()
                            }

                            Toggle(isOn: $showExamRecommendation) {
                                Label("Show Exam Recommendations", systemImage: "checkmark.seal")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .tint(StudyTheme.accent)
                            .onChange(of: showExamRecommendation) {
                                StudyHaptics.selection()
                            }
                        }
                        .glassCard(radius: 26, tint: StudyTheme.primary)

                        Button {
                            resetOnboarding()
                            StudyHaptics.tap()
                        } label: {
                            Label("Replay Onboarding", systemImage: "arrow.counterclockwise")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .liquidButtonStyle(prominent: true, tint: StudyTheme.accent)

                        VStack(alignment: .leading, spacing: 10) {
                            Button {
                                showResetProgressConfirm = true
                            } label: {
                                Label("Reset Progress", systemImage: "gobackward")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                            .liquidButtonStyle(prominent: true, tint: .orange)

                            Button {
                                showDeleteDecksConfirm = true
                            } label: {
                                Label("Delete All Decks", systemImage: "trash.fill")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                            .liquidButtonStyle(prominent: true, tint: .red)

                            Button {
                                showRestoreSamplesConfirm = true
                            } label: {
                                Label("Restore Sample Decks", systemImage: "arrow.clockwise.circle.fill")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                            .liquidButtonStyle(prominent: false, tint: StudyTheme.primary)

                            Text("\(store.decks.count) decks • \(store.totalCardCount) cards")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                        .glassCard(radius: 26, tint: Color.red.opacity(0.15))
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Settings")
            .toolbarBackground(.hidden, for: .navigationBar)
            .alert("Reset all progress?", isPresented: $showResetProgressConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    store.resetAllProgress()
                    StudyHaptics.milestone()
                }
            } message: {
                Text("This keeps your decks but resets mastery, streak-related reviews, and card scheduling.")
            }
            .alert("Delete all decks?", isPresented: $showDeleteDecksConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    store.deleteAllDecks()
                    StudyHaptics.error()
                }
            } message: {
                Text("This removes every deck and card from this device.")
            }
            .alert("Restore sample decks?", isPresented: $showRestoreSamplesConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Restore", role: .destructive) {
                    store.restoreSampleDecks()
                    StudyHaptics.success()
                }
            } message: {
                Text("This replaces current decks with starter sample decks.")
            }
        }
    }
}
