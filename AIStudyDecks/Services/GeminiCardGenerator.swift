import Foundation

struct NvidiaCardGenerator: CardGenerating {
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
        struct Message: Codable {
            let role: String
            let content: String
        }
        let model: String
        let messages: [Message]
        let temperature: Double
        let max_tokens: Int
    }

    private struct ResponseBody: Codable {
        struct APIError: Codable {
            let message: String?
        }
        struct Choice: Codable {
            struct Message: Codable {
                let content: String?
            }
            let message: Message?
        }
        let choices: [Choice]?
        let error: APIError?
    }

    private let apiKey: String?
    private let defaultModel: String
    private let deckModelChain: [String]
    private let examModelChain: [String]
    private let baseURL: String
    private let session: URLSession

    init(
        apiKey: String? = NvidiaCardGenerator.resolveAPIKey(),
        model: String = NvidiaCardGenerator.resolveModel(),
        deckModelChain: [String] = NvidiaCardGenerator.resolveDeckModelChain(),
        examModelChain: [String] = NvidiaCardGenerator.resolveExamModelChain(),
        baseURL: String = NvidiaCardGenerator.resolveBaseURL(),
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.defaultModel = model
        self.deckModelChain = deckModelChain
        self.examModelChain = examModelChain
        self.baseURL = baseURL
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

        let urlString = baseURL
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let chain = modelChain(for: context)
        var lastError: Error?

        for candidateModel in chain {
            do {
                request.httpBody = try JSONEncoder().encode(
                    RequestBody(
                        model: candidateModel,
                        messages: [.init(role: "user", content: prompt)],
                        temperature: 0.2,
                        max_tokens: 4000
                    )
                )

                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    let apiError = try? JSONDecoder().decode(ResponseBody.self, from: data).error?.message
                    throw CardGenerationError.providerError(apiError ?? "NVIDIA API error (\(http.statusCode)) on model \(candidateModel).")
                }
                let decoded = try JSONDecoder().decode(ResponseBody.self, from: data)
                if let message = decoded.error?.message, !message.isEmpty {
                    throw CardGenerationError.providerError("\(message) [model: \(candidateModel)]")
                }
                guard
                    let text = decoded.choices?.first?.message?.content,
                    !text.isEmpty
                else {
                    throw CardGenerationError.emptyResponse
                }
                return try parseCards(from: text, count: count, expected: bucketCounts)
            } catch {
                lastError = error
            }
        }

        throw lastError ?? CardGenerationError.providerError("All NVIDIA models in fallback chain failed.")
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
        let env = ProcessInfo.processInfo.environment["NVIDIA_API_KEY"]
        if let env, !env.isEmpty { return env }
        let plist = Bundle.main.object(forInfoDictionaryKey: "NVIDIA_API_KEY") as? String
        if let plist, !plist.isEmpty { return plist }
        let local = UserDefaults.standard.string(forKey: "nvidia_api_key")
        if let local, !local.isEmpty { return local }
        return nil
    }

    private static func resolveBaseURL() -> String {
        if let env = ProcessInfo.processInfo.environment["NVIDIA_BASE_URL"], !env.isEmpty {
            return env
        }
        if let plist = Bundle.main.object(forInfoDictionaryKey: "NVIDIA_BASE_URL") as? String, !plist.isEmpty {
            return plist
        }
        if let local = UserDefaults.standard.string(forKey: "nvidia_base_url"), !local.isEmpty {
            return local
        }
        return "https://integrate.api.nvidia.com/v1/chat/completions"
    }

    private static func resolveModel() -> String {
        if let env = ProcessInfo.processInfo.environment["NVIDIA_MODEL"], !env.isEmpty {
            return env
        }
        if let plist = Bundle.main.object(forInfoDictionaryKey: "NVIDIA_MODEL") as? String, !plist.isEmpty {
            return plist
        }
        if let local = UserDefaults.standard.string(forKey: "nvidia_model"), !local.isEmpty {
            return local
        }
        return "meta/llama-3.1-70b-instruct"
    }

    private static func resolveDeckModelChain() -> [String] {
        let configured = UserDefaults.standard.string(forKey: "nvidia_models_deck")
        let env = ProcessInfo.processInfo.environment["NVIDIA_MODELS_DECK"]
        let raw = configured ?? env ?? ""
        let parsed = raw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !parsed.isEmpty { return parsed }
        return [
            "deepseek-ai/deepseek-v4-flash",
            "meta/llama-3.1-70b-instruct",
            "nvidia/llama-3.3-nemotron-super-49b-v1.5"
        ]
    }

    private static func resolveExamModelChain() -> [String] {
        let configured = UserDefaults.standard.string(forKey: "nvidia_models_exam")
        let env = ProcessInfo.processInfo.environment["NVIDIA_MODELS_EXAM"]
        let raw = configured ?? env ?? ""
        let parsed = raw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !parsed.isEmpty { return parsed }
        return [
            "nvidia/llama-3.3-nemotron-super-49b-v1.5",
            "meta/llama-3.1-70b-instruct",
            "deepseek-ai/deepseek-v4-flash"
        ]
    }

    private func modelChain(for context: String) -> [String] {
        let lower = context.lowercased()
        let isExam = lower.contains("practice exam") || lower.contains("full subject-specific practice exam")
        let chain = (isExam ? examModelChain : deckModelChain)
        let fallback = [defaultModel]
        let merged = (chain + fallback).filter { !$0.isEmpty }
        var seen = Set<String>()
        return merged.filter { seen.insert($0).inserted }
    }
}

@available(*, deprecated, message: "Use NvidiaCardGenerator")
typealias GeminiCardGenerator = NvidiaCardGenerator
