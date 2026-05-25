import Foundation
import SwiftUI

@MainActor
final class StudyDeckStore: ObservableObject {
    @Published private(set) var decks: [StudyDeck] = []
    @Published private(set) var examAttempts: [ExamAttempt] = []
    @Published private(set) var studyLogs: [StudySessionLog] = []
    @Published private(set) var sharedDecks: [SharedDeckRecord] = []
    @Published private(set) var peerResults: [PeerQuizResult] = []

    private let storageURL: URL
    private let attemptsURL: URL
    private let logsURL: URL
    private let sharedDecksURL: URL
    private let peerResultsURL: URL
    private let calendar = Calendar.current

    init(storageURL: URL? = nil) {
        self.storageURL = storageURL ?? Self.defaultStorageURL
        self.attemptsURL = Self.defaultAttemptsURL
        self.logsURL = Self.defaultLogsURL
        self.sharedDecksURL = Self.defaultSharedDecksURL
        self.peerResultsURL = Self.defaultPeerResultsURL
        load()
        loadAttempts()
        loadLogs()
        loadSharedDecks()
        loadPeerResults()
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
    static var defaultLogsURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("study_logs.json")
    }
    static var defaultSharedDecksURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("shared_decks.json")
    }
    static var defaultPeerResultsURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("peer_results.json")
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

    var currentStreak: Int {
        let qualifyingDays = Set(studyLogs.filter { $0.minutes >= 20 }.map { calendar.startOfDay(for: $0.createdAt) })
        guard !qualifyingDays.isEmpty else { return 0 }
        var streak = 0
        var cursor = calendar.startOfDay(for: .now)
        while qualifyingDays.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    var longestStreak: Int {
        let days = Array(Set(studyLogs.filter { $0.minutes >= 20 }.map { calendar.startOfDay(for: $0.createdAt) })).sorted()
        guard !days.isEmpty else { return 0 }
        var best = 1
        var run = 1
        for index in 1..<days.count {
            if calendar.date(byAdding: .day, value: 1, to: days[index - 1]) == days[index] {
                run += 1
                best = max(best, run)
            } else {
                run = 1
            }
        }
        return best
    }

    var aiRecommendation: String {
        let subjects = Dictionary(grouping: studyLogs, by: \.subject)
        guard !subjects.isEmpty else {
            return "Start with a 20-minute focused session to initialize your AI study profile."
        }
        let ranked = subjects.map { key, logs -> (String, Int, Int) in
            let minutes = logs.reduce(0) { $0 + $1.minutes }
            let avgAccuracy = Int((Double(logs.reduce(0) { $0 + $1.accuracy }) / Double(max(logs.count, 1))).rounded())
            return (key, minutes, avgAccuracy)
        }
        let weakest = ranked.sorted { $0.2 < $1.2 }.first
        let strongest = ranked.sorted { $0.2 > $1.2 }.first
        guard let weakest, let strongest else {
            return "Keep consistency with at least 20 minutes today to maintain your streak."
        }
        return "You've studied \(strongest.0) for \(strongest.1) minutes at \(strongest.2)% accuracy. \(weakest.0) is at \(weakest.2)% accuracy over \(weakest.1) minutes. Recommendation: switch to \(weakest.0) for a focused 20-minute block."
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

    func logStudySession(subject: String, minutes: Int, accuracy: Int) {
        guard minutes > 0 else { return }
        studyLogs.insert(StudySessionLog(subject: subject, minutes: minutes, accuracy: accuracy), at: 0)
        saveLogs()
    }

    func shareDeck(deckID: UUID, permission: String = "clone") -> String {
        let code = String(deckID.uuidString.prefix(8)).uppercased()
        sharedDecks.insert(
            SharedDeckRecord(id: UUID(), sourceDeckID: deckID, shareCode: code, permission: permission, createdAt: .now),
            at: 0
        )
        saveSharedDecks()
        return code
    }

    func cloneSharedDeck(shareCode: String) -> Bool {
        guard let record = sharedDecks.first(where: { $0.shareCode == shareCode }),
              let source = deck(id: record.sourceDeckID) else { return false }
        createDeck(title: "\(source.title) (Clone)", subject: source.subject, notes: source.notes, cards: source.cards)
        return true
    }

    func savePeerQuizResult(deckID: UUID, seed: Int, userAlias: String, scorePercent: Int) {
        peerResults.insert(
            PeerQuizResult(id: UUID(), deckID: deckID, seed: seed, userAlias: userAlias, scorePercent: scorePercent, createdAt: .now),
            at: 0
        )
        savePeerResults()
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
        let base = deck.cards.filter { $0.dueDate <= .now }
        guard FeatureFlags.interleavedPractice else { return base }
        let pool = decks
            .filter { $0.id != deckID }
            .flatMap(\.cards)
            .filter { $0.dueDate <= .now }
            .shuffled()
        let mixCount = max(0, min(pool.count, Int(Double(base.count) * 0.18)))
        return (base + pool.prefix(mixCount)).shuffled()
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

        if FeatureFlags.spacedRepetition {
            let result = nextSchedule(for: card, rating: rating)
            card.intervalDays = result.intervalDays
            card.easeFactor = result.easeFactor
            card.dueDate = result.dueDate
        } else {
            card.intervalDays = 1
            card.dueDate = .now.addingTimeInterval(3600 * 24)
        }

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
    private func loadLogs() {
        do {
            let data = try Data(contentsOf: logsURL)
            studyLogs = try JSONDecoder().decode([StudySessionLog].self, from: data)
        } catch {
            studyLogs = []
        }
    }
    private func loadSharedDecks() {
        do {
            let data = try Data(contentsOf: sharedDecksURL)
            sharedDecks = try JSONDecoder().decode([SharedDeckRecord].self, from: data)
        } catch {
            sharedDecks = []
        }
    }
    private func loadPeerResults() {
        do {
            let data = try Data(contentsOf: peerResultsURL)
            peerResults = try JSONDecoder().decode([PeerQuizResult].self, from: data)
        } catch {
            peerResults = []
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
    private func saveLogs() {
        do {
            let data = try JSONEncoder().encode(studyLogs)
            try data.write(to: logsURL, options: .atomic)
        } catch {}
    }
    private func saveSharedDecks() {
        do {
            let data = try JSONEncoder().encode(sharedDecks)
            try data.write(to: sharedDecksURL, options: .atomic)
        } catch {}
    }
    private func savePeerResults() {
        do {
            let data = try JSONEncoder().encode(peerResults)
            try data.write(to: peerResultsURL, options: .atomic)
        } catch {}
    }
}
