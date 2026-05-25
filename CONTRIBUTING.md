# Contributing

Thanks for your interest in improving ExamForge AI.

## Development Workflow

1. Create a feature branch
2. Keep changes focused and testable
3. Run build/tests before opening a PR
4. Document user-facing changes in PR description

## Local Setup

- Use `project.yml` as the source of truth
- Regenerate project with `xcodegen generate`
- Keep API keys in `Config/Secrets.xcconfig` only

## Code Style

- Prefer small SwiftUI views and clear state flow
- Keep behavior deterministic for testing
- Avoid committing generated artifacts

