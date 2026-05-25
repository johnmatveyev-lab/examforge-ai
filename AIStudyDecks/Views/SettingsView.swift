import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: StudyDeckStore
    @Binding var hapticsEnabled: Bool
    @Binding var swipeTabsEnabled: Bool
    let resetOnboarding: () -> Void
    @AppStorage("study_auto_shuffle_choices") private var autoShuffleChoices = true
    @AppStorage("study_show_exam_recommendation") private var showExamRecommendation = true
    @AppStorage("study_is_premium") private var isPremium = false
    @AppStorage("feature_active_recall") private var featureActiveRecall = false
    @AppStorage("feature_spaced_repetition") private var featureSpacedRepetition = true
    @AppStorage("feature_dual_coding") private var featureDualCoding = false
    @AppStorage("feature_method_of_loci") private var featureMethodOfLoci = false
    @AppStorage("feature_interleaved_practice") private var featureInterleavedPractice = false
    @AppStorage("feature_pomodoro") private var featurePomodoro = false
    @AppStorage("feature_collaborative") private var featureCollaborative = false
    @AppStorage("feature_ai_mode") private var featureAIMode = false
    @AppStorage("nvidia_api_key") private var nvidiaAPIKey = ""
    @AppStorage("nvidia_base_url") private var nvidiaBaseURL = "https://integrate.api.nvidia.com/v1/chat/completions"
    @AppStorage("nvidia_model") private var nvidiaModel = "meta/llama-3.1-70b-instruct"
    @AppStorage("nvidia_models_deck") private var nvidiaDeckModels = "deepseek-ai/deepseek-v4-flash,meta/llama-3.1-70b-instruct,nvidia/llama-3.3-nemotron-super-49b-v1.5"
    @AppStorage("nvidia_models_exam") private var nvidiaExamModels = "nvidia/llama-3.3-nemotron-super-49b-v1.5,meta/llama-3.1-70b-instruct,deepseek-ai/deepseek-v4-flash"
    @State private var shareCode = ""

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
                            Toggle(isOn: $isPremium) {
                                Label("Premium Plan", systemImage: "crown.fill")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .tint(.yellow)
                            .onChange(of: isPremium) { StudyHaptics.selection() }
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

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Features Dashboard")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(StudyTheme.deepInk)
                            featureToggle("Active Recall Training", icon: "brain.head.profile", binding: $featureActiveRecall)
                            featureToggle("Spaced Repetition Scheduling", icon: "calendar.badge.clock", binding: $featureSpacedRepetition)
                            featureToggle("Dual Coding Integration", icon: "tablecells", binding: $featureDualCoding)
                            featureToggle("Method of Loci Mnemonics", icon: "house.fill", binding: $featureMethodOfLoci)
                            featureToggle("Interleaved Practice", icon: "shuffle", binding: $featureInterleavedPractice)
                            featureToggle("Pomodoro Study Technique", icon: "timer", binding: $featurePomodoro)
                            featureToggle("Collaborative Peer Study", icon: "person.2.fill", binding: $featureCollaborative)
                            featureToggle("Enable AI Mode", icon: "waveform.path.ecg", binding: $featureAIMode)
                        }
                        .glassCard(radius: 26, tint: StudyTheme.accent)

                        VStack(alignment: .leading, spacing: 10) {
                            Text("AI Provider: NVIDIA")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(StudyTheme.deepInk)
                            SecureField("NVIDIA API Key", text: $nvidiaAPIKey)
                                .textFieldStyle(.roundedBorder)
                            TextField("NVIDIA Base URL", text: $nvidiaBaseURL)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            TextField("NVIDIA Model", text: $nvidiaModel)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            TextField("Deck Fallback Models (comma-separated)", text: $nvidiaDeckModels)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            TextField("Exam Fallback Models (comma-separated)", text: $nvidiaExamModels)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Text("Used for AI deck and practice exam generation.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .glassCard(radius: 26, tint: .indigo)

                        if featureCollaborative {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Community Dashboard")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(StudyTheme.deepInk)
                                TextField("Enter share code to clone deck", text: $shareCode)
                                    .textFieldStyle(.roundedBorder)
                                Button {
                                    let _ = store.cloneSharedDeck(shareCode: shareCode.uppercased())
                                    StudyHaptics.selection()
                                    shareCode = ""
                                } label: {
                                    Label("Clone Shared Deck", systemImage: "square.and.arrow.down")
                                        .frame(maxWidth: .infinity)
                                }
                                .liquidButtonStyle(prominent: true, tint: StudyTheme.primary)

                                if !store.sharedDecks.isEmpty {
                                    Text("Shared Decks")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    ForEach(store.sharedDecks.prefix(4)) { shared in
                                        Text("• \(shared.shareCode) · \(shared.permission)")
                                            .font(.caption)
                                            .foregroundStyle(StudyTheme.deepInk)
                                    }
                                }
                                if !store.peerResults.isEmpty {
                                    Text("Peer Quiz Results")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                    ForEach(store.peerResults.prefix(4)) { result in
                                        Text("• \(result.userAlias): \(result.scorePercent)%")
                                            .font(.caption)
                                            .foregroundStyle(StudyTheme.deepInk)
                                    }
                                }
                            }
                            .glassCard(radius: 26, tint: .indigo)
                        }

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

    @ViewBuilder
    private func featureToggle(_ title: String, icon: String, binding: Binding<Bool>) -> some View {
        Toggle(isOn: binding) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
        }
        .tint(StudyTheme.primary)
        .onChange(of: binding.wrappedValue) {
            StudyHaptics.selection()
        }
    }
}
