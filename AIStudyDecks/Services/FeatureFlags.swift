import Foundation

enum FeatureFlags {
    static var activeRecall: Bool { UserDefaults.standard.bool(forKey: "feature_active_recall") }
    static var spacedRepetition: Bool { UserDefaults.standard.bool(forKey: "feature_spaced_repetition") }
    static var dualCoding: Bool { UserDefaults.standard.bool(forKey: "feature_dual_coding") }
    static var methodOfLoci: Bool { UserDefaults.standard.bool(forKey: "feature_method_of_loci") }
    static var interleavedPractice: Bool { UserDefaults.standard.bool(forKey: "feature_interleaved_practice") }
    static var pomodoro: Bool { UserDefaults.standard.bool(forKey: "feature_pomodoro") }
    static var collaborative: Bool { UserDefaults.standard.bool(forKey: "feature_collaborative") }
    static var aiMode: Bool { UserDefaults.standard.bool(forKey: "feature_ai_mode") }
    static var premium: Bool { UserDefaults.standard.bool(forKey: "study_is_premium") }
}

