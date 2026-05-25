import XCTest
@testable import AIStudyDecks

final class CardGeneratorTests: XCTestCase {
    func testFallbackCardCount() {
        let cards = CardGenerator.fallbackCards(
            topic: "Biology",
            context: "Cells",
            count: 8,
            difficulty: .beginner
        )
        XCTAssertEqual(cards.count, 8)
    }
}
