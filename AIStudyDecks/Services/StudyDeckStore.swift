import Foundation
import SwiftUI

@MainActor
final class StudyDeckStore: ObservableObject {
    @Published private(set) var decks: [StudyDeck] = []
    @Published private(set) var examAttempts: [ExamAttempt] = []

    private let storageURL: URL
    private let attemptsURL: URL
    private let calendar = Calendar.current

    init(storageURL: URL? = nil) {
        self.storageURL = storageURL ?? Self.defaultStorageURL
        self.attemptsURL = Self.defaultAttemptsURL
        load()
        loadAttempts()
        if decks.isEmpty {
            decks = StudyDeck.samples
            save()
        }
    }

    static var defaultStorageURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("study_decks.json")
    }

    static var defaultAttemptsURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("exam_attempts.json")
    }

    var dueCount: Int {
        decks.reduce(0) { $0 + $1.dueCount }
    }

    var totalCardCount: Int {
        decks.reduce(0) { $0 + $1.cards.count }
    }

    var averageRetentionRate: Double {
        guard !decks.isEmpty else { return 0 }
        let sum = decks.reduce(0.0) { $0 + $1.retentionRate }
        return sum / Double(decks.count)
    }

    var favoriteDeckCount: Int {
        decks.filter(\.isFavorite).count
    }

    var studiedTodayCount: Int {
        decks.flatMap(\.cards).filter { card in
            guard let reviewed = card.lastReviewedAt else { return false }
            return calendar.isDateInToday(reviewed)
        }.count
    }

    var reviewStreakDays: Int {
        let days = Set(
            decks
                .flatMap(\.cards)
                .compactMap(\.lastReviewedAt)
                .map { calendar.startOfDay(for: $0) }
        )
        guard !days.isEmpty else { return 0 }
        var streak = 0
        var cursor = calendar.startOfDay(for: .now)
        while days.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    var subjectPerformance: [SubjectPerformance] {
        let grouped = Dictionary(grouping: examAttempts, by: { $0.subject })
        return grouped.map { subject, attempts in
            let scores = attempts.map(\.scorePercent)
            let average = Int((Double(scores.reduce(0, +)) / Double(max(scores.count, 1))).rounded())
            return SubjectPerformance(
                subject: subject,
                attempts: attempts.count,
                averageScore: average,
                bestScore: scores.max() ?? 0,
                lastScore: attempts.sorted { $0.createdAt > $1.createdAt }.first?.scorePercent ?? 0
            )
        }
        .sorted { $0.averageScore > $1.averageScore }
    }

    func deck(id: UUID) -> StudyDeck? {
        decks.first { $0.id == id }
    }

    func createDeck(title: String, subject: String, notes: String, cards: [StudyCard]) {
        let now = Date()
        let deck = StudyDeck(
            title: title,
            subject: subject,
            notes: notes,
            cards: cards,
            isFavorite: false,
            createdAt: now,
            updatedAt: now
        )
        decks.insert(deck, at: 0)
        save()
    }

    func deleteDeck(id: UUID) {
        decks.removeAll { $0.id == id }
        save()
    }

    func deleteAllDecks() {
        decks.removeAll()
        save()
    }

    func resetAllProgress() {
        for deckIndex in decks.indices {
            for cardIndex in decks[deckIndex].cards.indices {
                decks[deckIndex].cards[cardIndex].intervalDays = 0
                decks[deckIndex].cards[cardIndex].easeFactor = 2.5
                decks[deckIndex].cards[cardIndex].dueDate = .now
                decks[deckIndex].cards[cardIndex].reviewCount = 0
                decks[deckIndex].cards[cardIndex].correctCount = 0
                decks[deckIndex].cards[cardIndex].lastReviewedAt = nil
            }
            decks[deckIndex].updatedAt = .now
        }
        save()
    }

    func restoreSampleDecks() {
        decks = StudyDeck.samples
        save()
    }

    func logExamAttempt(
        deckID: UUID,
        subject: String,
        totalQuestions: Int,
        correctAnswers: Int,
        durationSeconds: Int
    ) {
        let attempt = ExamAttempt(
            deckID: deckID,
            subject: subject,
            totalQuestions: totalQuestions,
            correctAnswers: correctAnswers,
            durationSeconds: durationSeconds
        )
        examAttempts.insert(attempt, at: 0)
        saveAttempts()
    }

    func clearAttemptHistory() {
        examAttempts.removeAll()
        saveAttempts()
    }

    func toggleFavorite(deckID: UUID) {
        guard let idx = decks.firstIndex(where: { $0.id == deckID }) else { return }
        decks[idx].isFavorite.toggle()
        decks[idx].updatedAt = .now
        save()
    }

    func filteredDecks(
        searchText: String,
        sort: DeckSortOption,
        favoritesOnly: Bool
    ) -> [StudyDeck] {
        var result = decks
        if favoritesOnly {
            result = result.filter(\.isFavorite)
        }
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.lowercased()
            result = result.filter {
                $0.title.lowercased().contains(query)
                || $0.subject.lowercased().contains(query)
                || $0.notes.lowercased().contains(query)
            }
        }

        switch sort {
        case .due:
            result.sort { lhs, rhs in
                if lhs.dueCount == rhs.dueCount {
                    return lhs.updatedAt > rhs.updatedAt
                }
                return lhs.dueCount > rhs.dueCount
            }
        case .newest:
            result.sort { $0.createdAt > $1.createdAt }
        case .mastery:
            result.sort { $0.retentionRate > $1.retentionRate }
        case .alphabetical:
            result.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
        return result
    }

    func dueCards(for deckID: UUID) -> [StudyCard] {
        guard let deck = deck(id: deckID) else { return [] }
        return deck.cards.filter { $0.dueDate <= .now }
    }

    func recordReview(deckID: UUID, cardID: UUID, rating: ReviewRating) {
        guard
            let deckIndex = decks.firstIndex(where: { $0.id == deckID }),
            let cardIndex = decks[deckIndex].cards.firstIndex(where: { $0.id == cardID })
        else { return }

        var card = decks[deckIndex].cards[cardIndex]
        card.reviewCount += 1
        if rating != .again {
            card.correctCount += 1
        }
        card.lastReviewedAt = .now

        let result = nextSchedule(for: card, rating: rating)
        card.intervalDays = result.intervalDays
        card.easeFactor = result.easeFactor
        card.dueDate = result.dueDate

        decks[deckIndex].cards[cardIndex] = card
        decks[deckIndex].updatedAt = .now
        save()
    }

    private func nextSchedule(for card: StudyCard, rating: ReviewRating) -> (intervalDays: Int, easeFactor: Double, dueDate: Date) {
        var interval = max(card.intervalDays, 1)
        var ease = max(card.easeFactor, 1.3)

        switch rating {
        case .again:
            interval = 1
            ease = max(1.3, ease - 0.2)
        case .hard:
            interval = max(2, Int(Double(interval) * 1.2))
            ease = max(1.3, ease - 0.15)
        case .good:
            interval = max(2, Int(Double(interval) * ease))
        case .easy:
            interval = max(3, Int(Double(interval) * (ease + 0.25)))
            ease += 0.1
        }

        let dueDate = Calendar.current.date(byAdding: .day, value: interval, to: .now) ?? .now
        return (interval, ease, dueDate)
    }

    private func load() {
        do {
            let data = try Data(contentsOf: storageURL)
            decks = try JSONDecoder().decode([StudyDeck].self, from: data)
        } catch {
            decks = []
        }
    }

    private func loadAttempts() {
        do {
            let data = try Data(contentsOf: attemptsURL)
            examAttempts = try JSONDecoder().decode([ExamAttempt].self, from: data)
        } catch {
            examAttempts = []
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(decks)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            // Keep UX resilient even if local persistence fails.
        }
    }

    private func saveAttempts() {
        do {
            let data = try JSONEncoder().encode(examAttempts)
            try data.write(to: attemptsURL, options: .atomic)
        } catch {
            // Keep UX resilient even if local persistence fails.
        }
    }
}
