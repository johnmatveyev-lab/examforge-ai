import Foundation

protocol CardGenerating {
    func generateCards(
        topic: String,
        context: String,
        count: Int,
        difficulty: CardDifficulty
    ) async throws -> [StudyCard]
}

enum CardGenerationError: Error, LocalizedError {
    case emptyResponse
    case missingAPIKey
    case invalidResponse
    case providerError(String)

    var errorDescription: String? {
        switch self {
        case .emptyResponse:
            return "The AI provider returned an empty response."
        case .missingAPIKey:
            return "Missing Gemini API key. Add `GEMINI_API_KEY` in your build settings."
        case .invalidResponse:
            return "The AI provider returned an invalid card format. Try again with more specific context."
        case .providerError(let message):
            return message
        }
    }
}

struct CardGenerator {
    private let provider: CardGenerating

    init(provider: CardGenerating? = nil) {
        self.provider = provider ?? GeminiCardGenerator()
    }

    func generateCards(
        topic: String,
        context: String,
        count: Int,
        difficulty: CardDifficulty
    ) async throws -> [StudyCard] {
        let safeCount = min(max(count, 3), 60)
        var remaining = safeCount
        var allCards: [StudyCard] = []
        let chunkSize = 20
        let totalChunks = Int(ceil(Double(safeCount) / Double(chunkSize)))
        var chunkIndex = 1

        while remaining > 0 {
            let requestCount = min(chunkSize, remaining)
            let chunkContext = totalChunks > 1
                ? "\(context)\n\nGenerate chunk \(chunkIndex) of \(totalChunks) with unique questions."
                : context

            let chunkCards = try await generateChunkWithRetry(
                topic: topic,
                context: chunkContext,
                count: requestCount,
                difficulty: difficulty
            )
            allCards.append(contentsOf: chunkCards)
            remaining -= chunkCards.count
            chunkIndex += 1
        }

        if allCards.count < safeCount {
            throw CardGenerationError.invalidResponse
        }
        return Array(allCards.prefix(safeCount))
    }

    private func generateChunkWithRetry(
        topic: String,
        context: String,
        count: Int,
        difficulty: CardDifficulty
    ) async throws -> [StudyCard] {
        var lastError: Error?
        for _ in 0..<3 {
            do {
                let cards = try await provider.generateCards(
                    topic: topic,
                    context: context,
                    count: count,
                    difficulty: difficulty
                )
                if cards.count == count {
                    return cards
                }
                lastError = CardGenerationError.invalidResponse
            } catch {
                lastError = error
            }
        }
        throw lastError ?? CardGenerationError.emptyResponse
    }

    static func fallbackCards(
        topic: String,
        context: String,
        count: Int,
        difficulty: CardDifficulty
    ) -> [StudyCard] {
        let stem = context.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = stem.isEmpty ? topic : "\(topic) — \(stem)"
        return (1...count).map { idx in
            let prompt: String
            let answer: String
            switch difficulty {
            case .beginner:
                prompt = "Core idea \(idx) in \(topic)?"
                answer = "\(base): define the concept in one clear sentence."
            case .intermediate:
                prompt = "How does concept \(idx) connect to the bigger topic?"
                answer = "\(base): explain mechanism, example, and a likely pitfall."
            case .advanced:
                prompt = "What tradeoff or edge case appears in concept \(idx)?"
                answer = "\(base): include a nuanced explanation with constraints."
            }
            return StudyCard(front: prompt, back: answer, dueDate: .now)
        }
    }
}
