import Foundation

struct GeminiCardGenerator: CardGenerating {
    private struct RawCard: Codable {
        let front: String
        let back: String
        let choices: [String]?
        let correctAnswerIndex: Int?
        let visualAid: String?
        let memoryPalaceAnchor: String?
        let difficulty: String?
    }

    private struct RequestBody: Codable {
        struct Content: Codable {
            struct Part: Codable {
                let text: String
            }
            let parts: [Part]
        }
        let contents: [Content]
    }

    private struct ResponseBody: Codable {
        struct APIError: Codable {
            let message: String?
        }
        struct Candidate: Codable {
            struct Content: Codable {
                struct Part: Codable {
                    let text: String?
                }
                let parts: [Part]?
            }
            let content: Content?
        }
        let candidates: [Candidate]?
        let error: APIError?
    }

    private let apiKey: String?
    private let model: String
    private let session: URLSession

    init(
        apiKey: String? = GeminiCardGenerator.resolveAPIKey(),
        model: String = GeminiCardGenerator.resolveModel(),
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
    }

    func generateCards(
        topic: String,
        context: String,
        count: Int,
        difficulty: CardDifficulty
    ) async throws -> [StudyCard] {
        guard let apiKey, !apiKey.isEmpty else {
            throw CardGenerationError.missingAPIKey
        }

        let bucketCounts = difficultyDistribution(total: count, preferred: difficulty)
        let emphasis = difficulty.title
        let dualCodingInstruction = FeatureFlags.dualCoding
            ? "- Add a `visualAid` field containing either an ASCII diagram, markdown table, or an image prompt.\n"
            : ""
        let lociInstruction = FeatureFlags.methodOfLoci
            ? "- Add a `memoryPalaceAnchor` field linking the concept to a familiar room/object.\n"
            : ""
        let prompt = """
        You are creating high-quality exam flashcards.
        Topic: "\(topic)"
        Context: \(context.isEmpty ? "General overview" : context)

        Requirements:
        - Create exactly \(count) cards.
        - Split cards by difficulty:
          - Beginner: \(bucketCounts.beginner)
          - Intermediate: \(bucketCounts.intermediate)
          - Expert: \(bucketCounts.advanced)
        - Emphasize \(emphasis) quality and depth.
        - Each card MUST have:
          - front: a single clear multiple-choice question
          - choices: exactly 4 answer options (short, plausible distractors)
          - correctAnswerIndex: integer 0..3 matching the correct choice
          - back: a correct concise explanation (1-4 sentences)
          - difficulty: one of ["beginner","intermediate","advanced"]
        \(dualCodingInstruction)\(lociInstruction)
        - Avoid placeholders, templates, and meta commentary.
        - Keep questions specific and testable.

        Return only valid JSON as an array:
        [
          {"front":"...", "choices":["...","...","...","..."], "correctAnswerIndex":1, "back":"...", "visualAid":"...", "memoryPalaceAnchor":"...", "difficulty":"beginner"}
        ]
        """

        let urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(apiKey)"
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            RequestBody(contents: [.init(parts: [.init(text: prompt)])])
        )

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let apiError = try? JSONDecoder().decode(ResponseBody.self, from: data).error?.message
            throw CardGenerationError.providerError(apiError ?? "Gemini API error (\(http.statusCode)).")
        }
        let decoded = try JSONDecoder().decode(ResponseBody.self, from: data)
        if let message = decoded.error?.message, !message.isEmpty {
            throw CardGenerationError.providerError(message)
        }
        guard
            let text = decoded.candidates?.first?.content?.parts?.first?.text,
            !text.isEmpty
        else {
            throw CardGenerationError.emptyResponse
        }

        return try parseCards(from: text, count: count, expected: bucketCounts)
    }

    private func parseCards(from text: String, count: Int, expected: DifficultyDistribution) throws -> [StudyCard] {
        let cleaned = text
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let jsonText = extractJSONArray(from: cleaned) ?? cleaned

        guard let data = jsonText.data(using: .utf8) else {
            throw CardGenerationError.emptyResponse
        }
        let parsed = try JSONDecoder().decode([RawCard].self, from: data)

        let filtered = parsed
            .prefix(count)
            .filter { isUsableCard($0) }
        guard filtered.count == count else {
            throw CardGenerationError.invalidResponse
        }

        let distribution = observedDistribution(cards: Array(filtered))
        guard distribution.beginner >= expected.beginner,
              distribution.intermediate >= expected.intermediate,
              distribution.advanced >= expected.advanced else {
            throw CardGenerationError.invalidResponse
        }

        return filtered.map {
            StudyCard(
                front: $0.front.trimmingCharacters(in: .whitespacesAndNewlines),
                back: $0.back.trimmingCharacters(in: .whitespacesAndNewlines),
                choices: $0.choices?.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) },
                correctAnswerIndex: $0.correctAnswerIndex,
                visualAid: $0.visualAid?.trimmingCharacters(in: .whitespacesAndNewlines),
                memoryPalaceAnchor: $0.memoryPalaceAnchor?.trimmingCharacters(in: .whitespacesAndNewlines),
                dueDate: .now
            )
        }
    }

    private struct DifficultyDistribution {
        let beginner: Int
        let intermediate: Int
        let advanced: Int
    }

    private func difficultyDistribution(total: Int, preferred: CardDifficulty) -> DifficultyDistribution {
        let base = total / 3
        var beginner = base
        var intermediate = base
        var advanced = base
        var remainder = total - (base * 3)

        while remainder > 0 {
            switch preferred {
            case .beginner:
                beginner += 1
            case .intermediate:
                intermediate += 1
            case .advanced:
                advanced += 1
            }
            remainder -= 1
        }

        return .init(beginner: beginner, intermediate: intermediate, advanced: advanced)
    }

    private func observedDistribution(cards: [RawCard]) -> DifficultyDistribution {
        var beginner = 0
        var intermediate = 0
        var advanced = 0
        for card in cards {
            switch card.difficulty?.lowercased() {
            case "beginner":
                beginner += 1
            case "intermediate":
                intermediate += 1
            case "advanced", "expert":
                advanced += 1
            default:
                break
            }
        }
        return .init(beginner: beginner, intermediate: intermediate, advanced: advanced)
    }

    private func extractJSONArray(from text: String) -> String? {
        guard let start = text.firstIndex(of: "["), let end = text.lastIndex(of: "]"), start < end else {
            return nil
        }
        return String(text[start...end])
    }

    private func isUsableCard(_ card: RawCard) -> Bool {
        let frontTrimmed = card.front.trimmingCharacters(in: .whitespacesAndNewlines)
        let backTrimmed = card.back.trimmingCharacters(in: .whitespacesAndNewlines)
        guard frontTrimmed.count >= 12, backTrimmed.count >= 24 else { return false }
        guard
            let choices = card.choices,
            choices.count == 4,
            let correct = card.correctAnswerIndex,
            choices.indices.contains(correct)
        else { return false }
        if choices.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 }) {
            return false
        }

        let placeholders = [
            "core idea",
            "define the concept",
            "concept 1",
            "placeholder",
            "lorem ipsum"
        ]
        let combined = "\(frontTrimmed.lowercased()) \(backTrimmed.lowercased())"
        if placeholders.contains(where: { combined.contains($0) }) {
            return false
        }
        return true
    }

    private static func resolveAPIKey() -> String? {
        let env = ProcessInfo.processInfo.environment["GEMINI_API_KEY"]
        if let env, !env.isEmpty { return env }
        let plist = Bundle.main.object(forInfoDictionaryKey: "GEMINI_API_KEY") as? String
        if let plist, !plist.isEmpty { return plist }
        return nil
    }

    private static func resolveModel() -> String {
        if let env = ProcessInfo.processInfo.environment["GEMINI_MODEL"], !env.isEmpty {
            return env
        }
        if let plist = Bundle.main.object(forInfoDictionaryKey: "GEMINI_MODEL") as? String, !plist.isEmpty {
            return plist
        }
        return "gemini-1.5-flash"
    }
}
