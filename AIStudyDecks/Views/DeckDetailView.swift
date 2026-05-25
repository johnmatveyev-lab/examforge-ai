import SwiftUI

struct DeckDetailView: View {
    @EnvironmentObject private var store: StudyDeckStore
    let deckID: UUID

    @State private var searchText = ""
    @State private var reviewPresented = false

    private var deck: StudyDeck? {
        store.deck(id: deckID)
    }

    private var filteredCards: [StudyCard] {
        guard let deck else { return [] }
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return deck.cards
        }
        let q = searchText.lowercased()
        return deck.cards.filter {
            $0.front.lowercased().contains(q) || $0.back.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            StudyBackground()

            if let deck {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(deck.title)
                                        .font(.system(.title2, design: .rounded).weight(.bold))
                                        .foregroundStyle(StudyTheme.deepInk)
                                    Text(deck.subject)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                                        store.toggleFavorite(deckID: deck.id)
                                    }
                                    StudyHaptics.tap()
                                } label: {
                                    Image(systemName: deck.isFavorite ? "star.fill" : "star")
                                        .font(.headline)
                                        .foregroundStyle(deck.isFavorite ? .yellow : StudyTheme.deepInk.opacity(0.82))
                                        .frame(width: 36, height: 36)
                                }
                                .liquidButtonStyle(prominent: deck.isFavorite, tint: deck.isFavorite ? .yellow : StudyTheme.primary)
                            }

                            HStack(spacing: 10) {
                                MetricCard(icon: "clock.badge.exclamationmark", title: "Due", value: "\(deck.dueCount)", color: StudyTheme.warning)
                                MetricCard(icon: "checkmark.seal", title: "Retention", value: "\(Int(deck.retentionRate * 100))%", color: StudyTheme.accent)
                            }

                            if !deck.notes.isEmpty {
                                Text(deck.notes)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .glassCard(radius: 30, tint: deck.isFavorite ? .yellow : StudyTheme.primary)

                        Button {
                            reviewPresented = true
                            StudyHaptics.tap()
                        } label: {
                            Label("Start Review", systemImage: "play.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .liquidButtonStyle(prominent: true, tint: StudyTheme.primary)

                        SectionHeaderRow(title: "Cards", subtitle: "\(filteredCards.count) shown")

                        ForEach(filteredCards) { card in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(card.front)
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(StudyTheme.deepInk)
                                Text(card.back)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                HStack(spacing: 8) {
                                    InfoPill(icon: "brain.head.profile", text: card.confidenceBand.rawValue)
                                    InfoPill(icon: "calendar", text: "Due \(card.dueDate.formatted(date: .abbreviated, time: .omitted))")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassCard(radius: 24, tint: StudyTheme.accent)
                        }
                    }
                    .padding(16)
                }
                .searchable(text: $searchText, prompt: "Search cards")
                .sheet(isPresented: $reviewPresented) {
                    NavigationStack {
                        ReviewSessionView(deckID: deckID)
                    }
                }
            } else {
                ContentUnavailableView("Deck Missing", systemImage: "exclamationmark.triangle")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}
