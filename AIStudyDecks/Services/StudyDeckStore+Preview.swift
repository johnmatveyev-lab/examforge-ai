import Foundation

extension StudyDeckStore {
    static var preview: StudyDeckStore {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("preview_study_decks_\(UUID().uuidString).json")
        let store = StudyDeckStore(storageURL: temp)
        return store
    }
}
