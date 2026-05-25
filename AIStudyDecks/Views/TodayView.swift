import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: StudyDeckStore

    private var dueDecks: [StudyDeck] {
        store.decks.filter { $0.dueCount > 0 }.sorted { $0.dueCount > $1.dueCount }
    }

    private var topDeck: StudyDeck? {
        dueDecks.first
    }

    private var milestone: StreakMilestone? {
        StreakMilestone.current(for: store.reviewStreakDays)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudyBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        LiquidHero(
                            title: "\(store.reviewStreakDays) day streak",
                            subtitle: "\(store.studiedTodayCount) cards studied today",
                            icon: "sparkles",
                            tint: StudyTheme.primary
                        )

                        if let milestone {
                            MilestoneRibbon(milestone: milestone)
                        }

                        if let topDeck {
                            NavigationLink {
                                ReviewSessionView(deckID: topDeck.id)
                            } label: {
                                Label("Resume \(topDeck.title)", systemImage: "play.fill")
                                    .font(.headline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .liquidButtonStyle(prominent: true, tint: StudyTheme.primary)
                            .simultaneousGesture(TapGesture().onEnded { StudyHaptics.tap() })
                        }

                        HStack(spacing: 10) {
                            MetricCard(
                                icon: "clock.badge.exclamationmark",
                                title: "Due",
                                value: "\(store.dueCount)",
                                color: StudyTheme.warning
                            )
                            MetricCard(
                                icon: "square.stack.3d.up",
                                title: "Cards",
                                value: "\(store.totalCardCount)",
                                color: StudyTheme.primary
                            )
                            MetricCard(
                                icon: "chart.line.uptrend.xyaxis",
                                title: "Retention",
                                value: "\(Int(store.averageRetentionRate * 100))%",
                                color: StudyTheme.accent
                            )
                        }

                        SectionHeaderRow(
                            title: "Due Now",
                            subtitle: dueDecks.isEmpty ? "You are caught up." : "\(dueDecks.count) decks need attention"
                        )

                        if dueDecks.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.title2)
                                    .foregroundStyle(StudyTheme.accent)
                                Text("All clear for now.")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(StudyTheme.deepInk)
                                Text("Create another deck or review later.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .glassCard(radius: 26, tint: StudyTheme.accent)
                        } else {
                            ForEach(dueDecks.prefix(5)) { deck in
                                NavigationLink {
                                    DeckDetailView(deckID: deck.id)
                                } label: {
                                    DeckRowCard(deck: deck)
                                }
                                .buttonStyle(.plain)
                                .simultaneousGesture(TapGesture().onEnded { StudyHaptics.selection() })
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("Today")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}
