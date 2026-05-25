import SwiftUI

struct ReviewSessionView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: StudyDeckStore

    let deckID: UUID

    @State private var dueCards: [StudyCard] = []
    @State private var cardIndex = 0
    @State private var completed = false
    @State private var showCelebration = false
    @State private var selectedChoiceIndex: Int?
    @State private var answerEvaluated = false
    @State private var sessionCorrect = 0
    @State private var sessionWrong = 0
    @AppStorage("study_auto_shuffle_choices") private var autoShuffleChoices = true
    @AppStorage("feature_active_recall") private var featureActiveRecall = false
    @AppStorage("feature_pomodoro") private var featurePomodoro = false
    @AppStorage("feature_ai_mode") private var featureAIMode = false
    @State private var choicesRevealed = false
    @State private var sessionStart = Date()
    @State private var focusSeconds = 25 * 60
    @State private var breakSeconds = 5 * 60
    @State private var inBreak = false
    @State private var timerPaused = false
    @State private var timerTask: Task<Void, Never>?

    private var deckTitle: String {
        store.deck(id: deckID)?.title ?? "Review"
    }

    private var currentCard: StudyCard? {
        guard dueCards.indices.contains(cardIndex) else { return nil }
        return dueCards[cardIndex]
    }

    private var progress: Double {
        guard !dueCards.isEmpty else { return 0 }
        return Double(cardIndex) / Double(dueCards.count)
    }

    private var sessionAccuracy: Int {
        guard !dueCards.isEmpty else { return 0 }
        return Int((Double(sessionCorrect) / Double(dueCards.count) * 100).rounded())
    }

    var body: some View {
        ZStack {
            StudyBackground()
            if completed || dueCards.isEmpty {
                completionView
            } else if let currentCard {
                sessionView(card: currentCard)
            }
        }
        .navigationTitle(deckTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Close") { dismiss() }
                    .liquidButtonStyle(tint: StudyTheme.primary)
            }
        }
        .onAppear {
            dueCards = store.dueCards(for: deckID)
            sessionStart = .now
            choicesRevealed = !featureActiveRecall
            if featurePomodoro {
                startPomodoroTimer()
            }
        }
        .onDisappear {
            timerTask?.cancel()
            let minutes = max(1, Int(Date().timeIntervalSince(sessionStart) / 60))
            if featureAIMode {
                store.logStudySession(subject: store.deck(id: deckID)?.subject ?? "General", minutes: minutes, accuracy: sessionAccuracy)
            }
            if completed {
                store.logExamAttempt(
                    deckID: deckID,
                    subject: store.deck(id: deckID)?.subject ?? "General",
                    totalQuestions: dueCards.count,
                    correctAnswers: sessionCorrect,
                    durationSeconds: Int(Date().timeIntervalSince(sessionStart))
                )
            }
        }
    }

    private var completionView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(StudyTheme.accent)
            Text("Session Complete")
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(StudyTheme.deepInk)
            Text("You reviewed \(dueCards.count) questions.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("Score: \(sessionCorrect) correct • \(sessionWrong) wrong • \(sessionAccuracy)%")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(StudyTheme.deepInk)
            Button("Done") { dismiss() }
                .liquidButtonStyle(prominent: true, tint: StudyTheme.primary)
        }
        .padding(24)
        .glassCard(radius: 32, tint: StudyTheme.accent)
        .overlay {
            if showCelebration {
                CelebrationBurst(tint: StudyTheme.accent)
            }
        }
        .padding(18)
        .onAppear {
            guard !dueCards.isEmpty else { return }
            showCelebration = true
        }
    }

    private func sessionView(card: StudyCard) -> some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Question \(cardIndex + 1) of \(dueCards.count)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(progress * 100))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(StudyTheme.deepInk)
                }
                ProgressView(value: progress)
                    .tint(StudyTheme.accent)
            }
            .glassCard(radius: 22, tint: StudyTheme.accent)

            VStack(alignment: .leading, spacing: 14) {
                Label("Question", systemImage: "questionmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(StudyTheme.primary)
                Text(card.front)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(StudyTheme.deepInk)

                if featureActiveRecall && !choicesRevealed {
                    Button {
                        choicesRevealed = true
                        StudyHaptics.selection()
                    } label: {
                        Label("Reveal Answers", systemImage: "eye.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .liquidButtonStyle(prominent: true, tint: StudyTheme.accent)
                }

                ForEach(Array(resolvedChoices(for: card).enumerated()), id: \.offset) { index, choice in
                    Button {
                        selectChoice(index: index, for: card)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Text(choiceLetter(index))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(StudyTheme.deepInk)
                                .frame(width: 24, height: 24)
                                .background(.white.opacity(0.5), in: Circle())
                            Text(choice)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(StudyTheme.deepInk)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            if answerEvaluated {
                                if index == displayedCorrectIndex(for: card) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                } else if index == selectedChoiceIndex {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.red)
                                }
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(choiceBackground(index: index, card: card), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(answerEvaluated || (featureActiveRecall && !choicesRevealed))
                    .opacity(featureActiveRecall && !choicesRevealed ? 0.32 : 1.0)
                    .blur(radius: featureActiveRecall && !choicesRevealed ? 6 : 0)
                }

                if answerEvaluated {
                    Divider().overlay(.white.opacity(0.5))
                    Label(answerStatusText(for: card), systemImage: answerStatusIcon(for: card))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(answerStatusColor(for: card))
                    Text(card.back)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 280, alignment: .topLeading)
            .glassCard(radius: 34, tint: StudyTheme.primary, interactive: true)

            if answerEvaluated {
                Button {
                    moveToNextCard()
                } label: {
                    Label(cardIndex + 1 >= dueCards.count ? "Finish Session" : "Next Question", systemImage: "arrow.right.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .liquidButtonStyle(prominent: true, tint: StudyTheme.primary)
            }
        }
        .padding(16)
        .overlay(alignment: .topTrailing) {
            if featurePomodoro {
                VStack(alignment: .trailing, spacing: 6) {
                    Text(inBreak ? "Break" : "Focus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(formatTime(inBreak ? breakSeconds : focusSeconds))
                        .font(.headline.monospacedDigit().weight(.bold))
                        .foregroundStyle(StudyTheme.deepInk)
                    Button(timerPaused ? "Resume" : "Pause") {
                        timerPaused.toggle()
                        StudyHaptics.selection()
                    }
                    .font(.caption.weight(.semibold))
                    .liquidButtonStyle(tint: StudyTheme.primary)
                }
                .padding(10)
                .glassCard(radius: 16, tint: .white)
                .padding(.top, 4)
            }
        }
    }

    private func selectChoice(index: Int, for card: StudyCard) {
        guard !answerEvaluated else { return }
        selectedChoiceIndex = index
        answerEvaluated = true

        let isCorrect = (displayedCorrectIndex(for: card) == index)
        store.recordReview(deckID: deckID, cardID: card.id, rating: isCorrect ? .good : .again)
        if isCorrect {
            sessionCorrect += 1
            StudyHaptics.success()
        } else {
            sessionWrong += 1
            StudyHaptics.error()
        }
    }

    private func moveToNextCard() {
        selectedChoiceIndex = nil
        answerEvaluated = false
        choicesRevealed = !featureActiveRecall
        if cardIndex + 1 >= dueCards.count {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                completed = true
            }
            StudyHaptics.milestone()
        } else {
            withAnimation(.snappy(duration: 0.26)) {
                cardIndex += 1
            }
            StudyHaptics.selection()
        }
    }

    private func resolvedChoices(for card: StudyCard) -> [String] {
        if let choices = card.choices, choices.count == 4 {
            return autoShuffleChoices ? stableShuffledChoices(for: card, choices: choices) : choices
        }
        return [
            card.back,
            "None of the above",
            "All of the above",
            "Insufficient information"
        ]
    }

    private func stableShuffledChoices(for card: StudyCard, choices: [String]) -> [String] {
        var generator = SeededGenerator(seed: card.id.uuidString.hashValue)
        return choices.shuffled(using: &generator)
    }

    private func choiceLetter(_ index: Int) -> String {
        let letters = ["A", "B", "C", "D"]
        return letters.indices.contains(index) ? letters[index] : "?"
    }

    private func choiceBackground(index: Int, card: StudyCard) -> Color {
        guard answerEvaluated else { return .white.opacity(0.34) }
        if index == displayedCorrectIndex(for: card) { return .green.opacity(0.20) }
        if index == selectedChoiceIndex { return .red.opacity(0.16) }
        return .white.opacity(0.24)
    }

    private func answerStatusText(for card: StudyCard) -> String {
        selectedChoiceIndex == displayedCorrectIndex(for: card) ? "Correct" : "Incorrect"
    }

    private func answerStatusIcon(for card: StudyCard) -> String {
        selectedChoiceIndex == displayedCorrectIndex(for: card) ? "checkmark.seal.fill" : "xmark.seal.fill"
    }

    private func answerStatusColor(for card: StudyCard) -> Color {
        selectedChoiceIndex == displayedCorrectIndex(for: card) ? .green : .red
    }

    private func displayedCorrectIndex(for card: StudyCard) -> Int {
        guard
            let choices = card.choices,
            choices.count == 4,
            let storedIndex = card.correctAnswerIndex,
            choices.indices.contains(storedIndex)
        else {
            return 0
        }
        guard autoShuffleChoices else { return storedIndex }
        let displayed = stableShuffledChoices(for: card, choices: choices)
        let answer = choices[storedIndex]
        return displayed.firstIndex(of: answer) ?? 0
    }

    private func startPomodoroTimer() {
        timerTask?.cancel()
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if timerPaused { continue }
                await MainActor.run {
                    if inBreak {
                        breakSeconds -= 1
                        if breakSeconds <= 0 {
                            inBreak = false
                            breakSeconds = 5 * 60
                            focusSeconds = 25 * 60
                            StudyHaptics.milestone()
                        }
                    } else {
                        focusSeconds -= 1
                        if focusSeconds <= 0 {
                            inBreak = true
                            StudyHaptics.success()
                        }
                    }
                }
            }
        }
    }

    private func formatTime(_ seconds: Int) -> String {
        let minutes = max(0, seconds) / 60
        let remaining = max(0, seconds) % 60
        return String(format: "%02d:%02d", minutes, remaining)
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        self.state = UInt64(bitPattern: Int64(seed)) &+ 0x9E3779B97F4A7C15
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
