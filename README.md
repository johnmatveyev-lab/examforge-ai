# ExamForge AI (Working Title)

AI-powered iOS exam trainer built with SwiftUI.

## What It Does

- Generates study decks and full practice exams by subject
- Uses 4-option MCQ with answer explanations
- Supports Beginner / Intermediate / Advanced difficulty coverage
- Scores review sessions with instant correctness feedback
- Tracks topic mastery and recommends exam attempts at 80%+
- Includes onboarding, settings controls, and progress analytics

## Product Roadmap

This codebase is being expanded toward:

1. Adaptive exams
2. Subject blueprints
3. Weak-area drill generation
4. Better explanation depth
5. Timed mode + pacing
6. Attempt history + trends
7. AI study plans
8. Gamified milestones

## Stack

- Swift 5 / SwiftUI
- XcodeGen (`project.yml`)
- Gemini API for generation
- Local JSON persistence

## Setup

1. Install Xcode 16+ and `xcodegen`
2. Copy local secrets:
   - `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig`
3. Add your Gemini key in `Config/Secrets.xcconfig`
4. Generate Xcode project:
   - `xcodegen generate`
5. Open `AIStudyDecks.xcodeproj` and run

## Repo Layout

- `AIStudyDecks/` app source
- `AIStudyDecksTests/` tests
- `Config/` local config templates
- `project.yml` XcodeGen source

## Security

- `Config/Secrets.xcconfig` is git-ignored
- Never commit real API keys

