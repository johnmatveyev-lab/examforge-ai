import Foundation

enum ReviewRating: Int, CaseIterable, Codable, Identifiable {
    case again
    case hard
    case good
    case easy

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .again: return "Again"
        case .hard: return "Hard"
        case .good: return "Good"
        case .easy: return "Easy"
        }
    }
}

enum DeckSortOption: String, CaseIterable, Codable, Identifiable {
    case due = "Due"
    case newest = "Newest"
    case mastery = "Mastery"
    case alphabetical = "A-Z"

    var id: String { rawValue }
}

enum ConfidenceBand: String {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
}

enum CardDifficulty: String, CaseIterable, Codable, Identifiable {
    case beginner
    case intermediate
    case advanced

    var id: String { rawValue }

    var title: String {
        rawValue.capitalized
    }
}

enum SubscriptionTier: String, Codable, CaseIterable, Identifiable {
    case free
    case premium

    var id: String { rawValue }
}

struct StudyCard: Identifiable, Codable, Hashable {
    let id: UUID
    var front: String
    var back: String
    var choices: [String]?
    var correctAnswerIndex: Int?
    var visualAid: String?
    var memoryPalaceAnchor: String?
    var intervalDays: Int
    var easeFactor: Double
    var dueDate: Date
    var reviewCount: Int
    var correctCount: Int
    var lastReviewedAt: Date?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        front: String,
        back: String,
        choices: [String]? = nil,
        correctAnswerIndex: Int? = nil,
        visualAid: String? = nil,
        memoryPalaceAnchor: String? = nil,
        intervalDays: Int = 0,
        easeFactor: Double = 2.5,
        dueDate: Date = .now,
        reviewCount: Int = 0,
        correctCount: Int = 0,
        lastReviewedAt: Date? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.front = front
        self.back = back
        self.choices = choices
        self.correctAnswerIndex = correctAnswerIndex
        self.visualAid = visualAid
        self.memoryPalaceAnchor = memoryPalaceAnchor
        self.intervalDays = intervalDays
        self.easeFactor = easeFactor
        self.dueDate = dueDate
        self.reviewCount = reviewCount
        self.correctCount = correctCount
        self.lastReviewedAt = lastReviewedAt
        self.createdAt = createdAt
    }

    var confidenceBand: ConfidenceBand {
        guard reviewCount > 0 else { return .low }
        let ratio = Double(correctCount) / Double(reviewCount)
        if ratio >= 0.85 { return .high }
        if ratio >= 0.6 { return .medium }
        return .low
    }

    var successRate: Double {
        guard reviewCount > 0 else { return 0 }
        return Double(correctCount) / Double(reviewCount)
    }

    var hasMultipleChoice: Bool {
        guard let choices, let correctAnswerIndex else { return false }
        return choices.count == 4 && choices.indices.contains(correctAnswerIndex)
    }
}

struct StudyDeck: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var subject: String
    var notes: String
    var cards: [StudyCard]
    var isFavorite: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        subject: String,
        notes: String = "",
        cards: [StudyCard] = [],
        isFavorite: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.subject = subject
        self.notes = notes
        self.cards = cards
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var dueCount: Int {
        cards.filter { $0.dueDate <= .now }.count
    }

    var retentionRate: Double {
        let totalReviews = cards.reduce(0) { $0 + $1.reviewCount }
        guard totalReviews > 0 else { return 0 }
        let totalCorrect = cards.reduce(0) { $0 + $1.correctCount }
        return Double(totalCorrect) / Double(totalReviews)
    }

    var masteryPercentage: Int {
        Int((retentionRate * 100).rounded())
    }

    var isExamReady: Bool {
        masteryPercentage >= 80
    }
}

struct ExamAttempt: Identifiable, Codable, Hashable {
    let id: UUID
    let deckID: UUID
    let subject: String
    let totalQuestions: Int
    let correctAnswers: Int
    let durationSeconds: Int
    let createdAt: Date

    init(
        id: UUID = UUID(),
        deckID: UUID,
        subject: String,
        totalQuestions: Int,
        correctAnswers: Int,
        durationSeconds: Int,
        createdAt: Date = .now
    ) {
        self.id = id
        self.deckID = deckID
        self.subject = subject
        self.totalQuestions = totalQuestions
        self.correctAnswers = correctAnswers
        self.durationSeconds = durationSeconds
        self.createdAt = createdAt
    }

    var scorePercent: Int {
        guard totalQuestions > 0 else { return 0 }
        return Int((Double(correctAnswers) / Double(totalQuestions) * 100).rounded())
    }
}

struct SubjectPerformance: Identifiable, Hashable {
    let id: String
    let subject: String
    let attempts: Int
    let averageScore: Int
    let bestScore: Int
    let lastScore: Int

    init(subject: String, attempts: Int, averageScore: Int, bestScore: Int, lastScore: Int) {
        self.subject = subject
        self.attempts = attempts
        self.averageScore = averageScore
        self.bestScore = bestScore
        self.lastScore = lastScore
        self.id = subject.lowercased()
    }
}

struct StudySessionLog: Identifiable, Codable, Hashable {
    let id: UUID
    let subject: String
    let minutes: Int
    let accuracy: Int
    let createdAt: Date

    init(id: UUID = UUID(), subject: String, minutes: Int, accuracy: Int, createdAt: Date = .now) {
        self.id = id
        self.subject = subject
        self.minutes = minutes
        self.accuracy = accuracy
        self.createdAt = createdAt
    }
}

struct SharedDeckRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let sourceDeckID: UUID
    let shareCode: String
    let permission: String
    let createdAt: Date
}

struct PeerQuizResult: Identifiable, Codable, Hashable {
    let id: UUID
    let deckID: UUID
    let seed: Int
    let userAlias: String
    let scorePercent: Int
    let createdAt: Date
}

extension StudyDeck {
    static let samples: [StudyDeck] = [
        StudyDeck(
            title: "Biology Essentials",
            subject: "Science",
            notes: "Cell structures, genetics, and systems.",
            cards: [
                StudyCard(front: "What is the mitochondria known as?", back: "The powerhouse of the cell.", dueDate: .now),
                StudyCard(front: "What carries genetic information?", back: "DNA.", dueDate: .now.addingTimeInterval(86_400))
            ],
            isFavorite: true
        ),
        StudyDeck(
            title: "US History Quick Facts",
            subject: "History",
            notes: "High-frequency exam prompts.",
            cards: [
                StudyCard(front: "Year of the Declaration of Independence?", back: "1776", dueDate: .now),
                StudyCard(front: "Who wrote the Federalist Papers with Hamilton?", back: "James Madison and John Jay.", dueDate: .now)
            ]
        )
    ]
}
