import SwiftUI

struct DecksView: View {
    @EnvironmentObject private var store: StudyDeckStore
    @State private var searchText = ""
    @State private var sortOption: DeckSortOption = .due
    @State private var favoritesOnly = false

    private var decks: [StudyDeck] {
        store.filteredDecks(
            searchText: searchText,
            sort: sortOption,
            favoritesOnly: favoritesOnly
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudyBackground()
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Menu {
                            ForEach(DeckSortOption.allCases) { option in
                                Button(option.rawValue) {
                                    sortOption = option
                                    StudyHaptics.selection()
                                }
                            }
                        } label: {
                            Label(sortOption.rawValue, systemImage: "arrow.up.arrow.down")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .liquidButtonStyle(tint: StudyTheme.primary)

                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                favoritesOnly.toggle()
                            }
                            StudyHaptics.tap()
                        } label: {
                            Image(systemName: favoritesOnly ? "star.fill" : "star")
                                .font(.headline)
                                .frame(width: 44, height: 36)
                        }
                        .liquidButtonStyle(prominent: favoritesOnly, tint: favoritesOnly ? .yellow : StudyTheme.primary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                    if decks.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "square.stack.3d.up.slash")
                                .font(.title2)
                                .foregroundStyle(StudyTheme.primary)
                            Text("No decks found")
                                .font(.headline)
                                .foregroundStyle(StudyTheme.deepInk)
                            Text("Adjust filters or create a new deck.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 80)
                    } else {
                        List {
                            ForEach(decks) { deck in
                                NavigationLink {
                                    DeckDetailView(deckID: deck.id)
                                } label: {
                                    DeckRowCard(deck: deck)
                                        .listRowInsets(.init(top: 8, leading: 0, bottom: 8, trailing: 0))
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(Color.clear)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        store.deleteDeck(id: deck.id)
                                        StudyHaptics.selection()
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .swipeActions(edge: .leading) {
                                    Button {
                                        store.toggleFavorite(deckID: deck.id)
                                        StudyHaptics.tap()
                                    } label: {
                                        Label("Favorite", systemImage: deck.isFavorite ? "star.slash" : "star")
                                    }
                                    .tint(.yellow)
                                }
                            }
                        }
                        .clearListSurface()
                    }
                }
            }
            .navigationTitle("Decks")
            .searchable(text: $searchText, prompt: "Search titles, subjects, notes")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}
