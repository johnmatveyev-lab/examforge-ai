import SwiftUI

struct StudyProgressView: View {
    @EnvironmentObject private var store: StudyDeckStore
    @AppStorage("study_show_exam_recommendation") private var showExamRecommendation = true
    @AppStorage("feature_ai_mode") private var featureAIMode = false

    private var strongestDecks: [StudyDeck] {
        store.decks.sorted { $0.retentionRate > $1.retentionRate }
    }

    private var examReadyDecks: [StudyDeck] {
        strongestDecks.filter { $0.isExamReady }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudyBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        LiquidHero(
                            title: "Progress",
                            subtitle: "\(store.totalCardCount) cards across \(store.decks.count) decks",
                            icon: "chart.xyaxis.line",
                            tint: StudyTheme.accent
                        )

                        HStack(spacing: 10) {
                            MetricCard(icon: "flame.fill", title: "Streak", value: "\(store.reviewStreakDays)", color: .orange)
                            MetricCard(icon: "star.fill", title: "Favorites", value: "\(store.favoriteDeckCount)", color: .yellow)
                        }

                        if featureAIMode {
                            HStack(spacing: 10) {
                                MetricCard(icon: "bolt.fill", title: "Current Streak", value: "\(store.currentStreak)", color: .orange)
                                MetricCard(icon: "trophy.fill", title: "Longest", value: "\(store.longestStreak)", color: .yellow)
                            }
                        }

                        MetricCard(
                            icon: "calendar.badge.clock",
                            title: "Studied Today",
                            value: "\(store.studiedTodayCount)",
                            color: StudyTheme.accent
                        )

                        if showExamRecommendation && !examReadyDecks.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Exam Recommendation", systemImage: "checkmark.seal.fill")
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(.green)
                                Text("You're at 80%+ in \(examReadyDecks.count) topic\(examReadyDecks.count == 1 ? "" : "s"). Consider taking the exam in:")
                                    .font(.subheadline)
                                    .foregroundStyle(StudyTheme.deepInk)
                                ForEach(examReadyDecks.prefix(3)) { deck in
                                    Text("• \(deck.subject) (\(deck.masteryPercentage)%)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(StudyTheme.deepInk)
                                }
                            }
                            .glassCard(radius: 24, tint: .green)
                        }

                        if featureAIMode {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("AI Recommendation", systemImage: "waveform.path.ecg")
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(StudyTheme.deepInk)
                                Text(store.aiRecommendation)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .glassCard(radius: 24, tint: .indigo)
                        }

                        if !store.subjectPerformance.isEmpty {
                            SectionHeaderRow(title: "Exam Attempts", subtitle: "Average score by subject")
                            ForEach(store.subjectPerformance) { row in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(row.subject)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(StudyTheme.deepInk)
                                        Spacer()
                                        Text("Avg \(row.averageScore)%")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(StudyTheme.deepInk)
                                    }
                                    GeometryReader { proxy in
                                        let width = max(proxy.size.width * (Double(row.averageScore) / 100.0), 8)
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(.white.opacity(0.35))
                                            Capsule().fill(LinearGradient(colors: [.indigo, .blue], startPoint: .leading, endPoint: .trailing))
                                                .frame(width: width)
                                        }
                                    }
                                    .frame(height: 10)
                                    Text("Best \(row.bestScore)% • Last \(row.lastScore)% • \(row.attempts) attempts")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .glassCard(radius: 20, tint: .indigo)
                            }
                        }

                        SectionHeaderRow(title: "Mastery", subtitle: "Top performing decks")
                        ForEach(strongestDecks.prefix(5)) { deck in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(deck.title)
                                        .font(.headline.weight(.semibold))
                                        .foregroundStyle(StudyTheme.deepInk)
                                    Spacer()
                                    Text("\(deck.masteryPercentage)%")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(StudyTheme.deepInk)
                                }
                                GeometryReader { proxy in
                                    let width = max(proxy.size.width * deck.retentionRate, 8)
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(.white.opacity(0.42))
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [StudyTheme.primary, StudyTheme.accent],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: width)
                                    }
                                }
                                .frame(height: 11)

                                if deck.isExamReady {
                                    Label("Exam recommended", systemImage: "checkmark.shield.fill")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.green)
                                }
                            }
                            .glassCard(radius: 24, tint: StudyTheme.accent)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Progress")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}
