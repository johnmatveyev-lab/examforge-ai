import SwiftUI

enum GenerationMode: String, CaseIterable, Identifiable {
    case deck = "Study Deck"
    case exam = "Practice Exam"

    var id: String { rawValue }
}

struct CreateDeckView: View {
    @EnvironmentObject private var store: StudyDeckStore
    @AppStorage("study_is_premium") private var isPremium = false
    @State private var title = ""
    @State private var subject = ""
    @State private var notes = ""
    @State private var count = 12
    @State private var difficulty: CardDifficulty = .intermediate
    @State private var mode: GenerationMode = .deck
    @State private var generating = false
    @State private var bannerText: String?
    @State private var bannerIsError = false

    private let generator = CardGenerator()

    var body: some View {
        NavigationStack {
            ZStack {
                StudyBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        LiquidHero(
                            title: "AI Deck Builder",
                            subtitle: isPremium ? "Generate adaptive decks and premium practice exams." : "Generate decks and starter exams in the free plan.",
                            icon: "wand.and.stars",
                            tint: StudyTheme.primary
                        )

                        VStack(alignment: .leading, spacing: 10) {
                            LiquidTextField(title: "Deck title", text: $title)
                            LiquidTextField(title: "Subject", text: $subject)
                            LiquidTextField(title: "Context notes (optional)", text: $notes, axis: .vertical, lineLimit: 3...6)
                        }
                        .glassCard(radius: 28, tint: StudyTheme.primary)

                        VStack(alignment: .leading, spacing: 14) {
                            Text("Mode")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(StudyTheme.deepInk)
                            Picker("Mode", selection: $mode) {
                                ForEach(GenerationMode.allCases) { item in
                                    Text(item.rawValue).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: mode) {
                                StudyHaptics.selection()
                                if mode == .exam {
                                    count = 40
                                } else {
                                    count = 12
                                }
                            }

                            Text("Difficulty")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(StudyTheme.deepInk)
                            Picker("Difficulty", selection: $difficulty) {
                                ForEach(CardDifficulty.allCases) { level in
                                    Text(level.title).tag(level)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: difficulty) {
                                StudyHaptics.selection()
                            }

                            Stepper(
                                value: $count,
                                in: mode == .exam ? 20...(isPremium ? 60 : 30) : 6...(isPremium ? 40 : 20),
                                step: mode == .exam ? 5 : 2
                            ) {
                                Text(mode == .exam ? "Questions: \(count)" : "Cards: \(count)")
                                    .foregroundStyle(StudyTheme.deepInk)
                                    .font(.subheadline.weight(.medium))
                            }
                            .onChange(of: count) {
                                StudyHaptics.selection()
                            }
                        }
                        .glassCard(radius: 28, tint: StudyTheme.accent)

                        if !isPremium {
                            Text("Free plan: up to 20 cards per deck and 30 exam questions.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard(radius: 18, tint: .yellow)
                        }

                        Button {
                            StudyHaptics.tap()
                            Task { await generateDeck() }
                        } label: {
                            if generating {
                                ProgressView()
                                    .frame(maxWidth: .infinity)
                            } else {
                                Label(mode == .exam ? "Generate Practice Exam" : "Generate Deck", systemImage: "sparkles")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .liquidButtonStyle(prominent: true, tint: StudyTheme.primary)
                        .disabled(generating || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if let bannerText {
                            Label(bannerText, systemImage: bannerIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(bannerIsError ? .red : StudyTheme.deepInk)
                                .glassCard(radius: 18, tint: bannerIsError ? Color.red.opacity(0.2) : StudyTheme.accent)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Create")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    private func generateDeck() async {
        withAnimation(.snappy(duration: 0.22)) {
            generating = true
            bannerText = nil
            bannerIsError = false
        }
        do {
            let titleText = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let subjectText = subject.trimmingCharacters(in: .whitespacesAndNewlines)
            let notesText = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            let generationContext: String
            if mode == .exam {
                generationContext = [notesText, "Generate a full subject-specific practice exam. Questions should mimic real exam style and cover breadth across the subject."]
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
            } else {
                generationContext = notesText
            }

            let effectiveCount = mode == .exam ? min(count, isPremium ? 60 : 30) : min(count, isPremium ? 40 : 20)
            let cards = try await generator.generateCards(
                topic: subjectText,
                context: generationContext,
                count: effectiveCount,
                difficulty: difficulty
            )
            store.createDeck(
                title: mode == .exam ? "\(titleText) (Practice Exam)" : titleText,
                subject: subjectText,
                notes: notesText,
                cards: cards
            )
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                generating = false
                bannerText = mode == .exam
                    ? "Practice exam generated with \(cards.count) questions."
                    : "Deck generated with \(cards.count) cards."
                bannerIsError = false
            }
            StudyHaptics.success()
            title = ""
            subject = ""
            notes = ""
            count = 12
            difficulty = .intermediate
            mode = .deck
        } catch {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) {
                generating = false
                bannerText = (error as? LocalizedError)?.errorDescription ?? "Couldn't generate cards. Check API key and try again."
                bannerIsError = true
            }
            StudyHaptics.error()
        }
    }
}
