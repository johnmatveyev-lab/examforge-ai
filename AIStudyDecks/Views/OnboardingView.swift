import SwiftUI

struct OnboardingView: View {
    let onContinue: () -> Void

    @State private var page = 0
    @AppStorage("study_haptics_enabled") private var hapticsEnabled = true
    @AppStorage("study_swipe_tabs_enabled") private var swipeTabsEnabled = true
    @AppStorage("study_auto_shuffle_choices") private var autoShuffleChoices = true
    @AppStorage("study_show_exam_recommendation") private var showExamRecommendation = true

    private let pages: [OnboardingPage] = [
        .init(
            title: "Welcome",
            subtitle: "Build AI study decks and full practice exams in minutes.",
            icon: "sparkles.rectangle.stack.fill",
            tint: StudyTheme.primary,
            bullets: [
                "Generate topic decks or subject-specific practice exams",
                "Every card uses 4-option multiple choice",
                "Track mastery by topic with exam readiness signals"
            ]
        ),
        .init(
            title: "Create Smarter",
            subtitle: "Use Beginner, Intermediate, and Expert depth in every generation.",
            icon: "wand.and.stars",
            tint: .indigo,
            bullets: [
                "AI builds balanced difficulty coverage",
                "Practice Exam mode supports larger question sets",
                "Cards include answer explanations for learning"
            ]
        ),
        .init(
            title: "Review & Score",
            subtitle: "Answer each question, get instant feedback, and finish with a score.",
            icon: "checkmark.circle.badge.questionmark",
            tint: StudyTheme.accent,
            bullets: [
                "Immediate right/wrong feedback on each question",
                "Session summary shows correct, wrong, and percentage",
                "Progress persists into your topic mastery"
            ]
        ),
        .init(
            title: "Progress & Exam Readiness",
            subtitle: "Hit 80%+ mastery and get recommendations to take the exam.",
            icon: "chart.xyaxis.line",
            tint: .green,
            bullets: [
                "Per-topic percentage tracking in Progress",
                "Exam recommendation appears at 80%+",
                "Settings can reset progress or clear decks safely"
            ]
        )
    ]

    var body: some View {
        ZStack {
            StudyBackground()

            VStack(spacing: 16) {
                headerBar

                if page < pages.count {
                    featurePage(pages[page])
                } else {
                    quickSetupPage
                }

                pageDots
                footerControls
            }
            .padding(20)
        }
    }

    private var headerBar: some View {
        HStack {
            if page > 0 {
                Button {
                    page -= 1
                    StudyHaptics.selection()
                } label: {
                    Label("Back", systemImage: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                }
                .liquidButtonStyle(tint: StudyTheme.primary)
            } else {
                Color.clear.frame(width: 64, height: 1)
            }

            Spacer()

            Button {
                completeOnboarding()
            } label: {
                Text("Skip")
                    .font(.subheadline.weight(.semibold))
            }
            .liquidButtonStyle(tint: StudyTheme.accent)
        }
    }

    private func featurePage(_ pageData: OnboardingPage) -> some View {
        VStack(spacing: 16) {
            Spacer(minLength: 6)
            LiquidHero(
                title: pageData.title,
                subtitle: pageData.subtitle,
                icon: pageData.icon,
                tint: pageData.tint
            )
            VStack(alignment: .leading, spacing: 10) {
                ForEach(pageData.bullets, id: \.self) { bullet in
                    Label(bullet, systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(StudyTheme.deepInk)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 24, tint: pageData.tint)
            Spacer()
        }
    }

    private var quickSetupPage: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 6)
            LiquidHero(
                title: "Quick Setup",
                subtitle: "Choose your defaults. You can change these anytime in Settings.",
                icon: "slider.horizontal.3",
                tint: StudyTheme.primary
            )

            VStack(alignment: .leading, spacing: 12) {
                Toggle("Haptics", isOn: $hapticsEnabled)
                    .tint(StudyTheme.primary)
                Toggle("Swipe Between Tabs", isOn: $swipeTabsEnabled)
                    .tint(StudyTheme.accent)
                Toggle("Shuffle MCQ Choices", isOn: $autoShuffleChoices)
                    .tint(.indigo)
                Toggle("Show Exam Recommendations", isOn: $showExamRecommendation)
                    .tint(.green)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(StudyTheme.deepInk)
            .glassCard(radius: 24, tint: StudyTheme.accent)
            Spacer()
        }
    }

    private var pageDots: some View {
        let totalPages = pages.count + 1
        return HStack(spacing: 8) {
            ForEach(0..<totalPages, id: \.self) { idx in
                Capsule()
                    .fill(idx == page ? StudyTheme.primary : Color.white.opacity(0.42))
                    .frame(width: idx == page ? 28 : 10, height: 10)
                    .animation(.snappy(duration: 0.25), value: page)
            }
        }
    }

    private var footerControls: some View {
        Button {
            if page < pages.count {
                page += 1
                StudyHaptics.selection()
            } else {
                completeOnboarding()
            }
        } label: {
            Label(page < pages.count ? "Next" : "Start Studying", systemImage: page < pages.count ? "arrow.right" : "checkmark.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .liquidButtonStyle(prominent: true, tint: page < pages.count ? pages[page].tint : StudyTheme.primary)
    }

    private func completeOnboarding() {
        StudyHaptics.success()
        onContinue()
    }
}

private struct OnboardingPage {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let bullets: [String]
}
