import SwiftUI
import UIKit

enum StudyTheme {
    static let primary = Color(red: 0.15, green: 0.40, blue: 0.96)
    static let accent = Color(red: 0.06, green: 0.70, blue: 0.62)
    static let warning = Color(red: 0.95, green: 0.34, blue: 0.33)
    static let ink = Color(red: 0.96, green: 0.98, blue: 1.0)
    static let mutedInk = Color.white.opacity(0.72)
    static let deepInk = Color(red: 0.08, green: 0.10, blue: 0.16)
    static let backgroundTop = Color(red: 0.92, green: 0.96, blue: 1.0)
    static let backgroundMid = Color(red: 0.80, green: 0.88, blue: 0.98)
    static let backgroundBottom = Color(red: 0.66, green: 0.74, blue: 0.90)
    static let glassStroke = Color.white.opacity(0.36)
    static let glassFill = Color.white.opacity(0.16)
    static let cornerRadius: CGFloat = 28
    static let controlRadius: CGFloat = 18
}

enum StudyHaptics {
    private static var enabled: Bool {
        if UserDefaults.standard.object(forKey: "study_haptics_enabled") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "study_haptics_enabled")
    }

    static func tap() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func selection() {
        guard enabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func milestone() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 0.9)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

struct StreakMilestone: Identifiable, Equatable {
    let days: Int
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color

    var id: Int { days }

    static func current(for streak: Int) -> StreakMilestone? {
        let milestones = [
            StreakMilestone(days: 1, title: "Spark started", subtitle: "First day locked in.", icon: "sparkles", tint: StudyTheme.primary),
            StreakMilestone(days: 3, title: "On a roll", subtitle: "Three study days in rhythm.", icon: "flame.fill", tint: .orange),
            StreakMilestone(days: 7, title: "Weekly win", subtitle: "A full week of momentum.", icon: "trophy.fill", tint: .yellow),
            StreakMilestone(days: 14, title: "Memory engine", subtitle: "Two weeks of compounding recall.", icon: "brain.head.profile", tint: StudyTheme.accent),
            StreakMilestone(days: 30, title: "Study legend", subtitle: "Thirty days of showing up.", icon: "crown.fill", tint: .purple)
        ]
        return milestones.last { streak >= $0.days }
    }
}

struct StudyBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(
                    colors: [
                        StudyTheme.backgroundTop,
                        StudyTheme.backgroundMid,
                        StudyTheme.backgroundBottom
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                GeometryReader { proxy in
                    let w = proxy.size.width
                    let h = proxy.size.height
                    ZStack {
                        Circle()
                            .fill(StudyTheme.primary.opacity(0.16))
                            .frame(width: w * 0.62)
                            .blur(radius: 36)
                            .offset(x: sin(t * 0.33) * w * 0.18, y: cos(t * 0.29) * h * 0.11)
                        Circle()
                            .fill(StudyTheme.accent.opacity(0.18))
                            .frame(width: w * 0.58)
                            .blur(radius: 42)
                            .offset(x: cos(t * 0.27 + 1.4) * w * 0.22, y: sin(t * 0.31 + 0.8) * h * 0.12)
                    }
                }
                .allowsHitTesting(false)

                LinearGradient(
                    colors: [
                        StudyTheme.primary.opacity(0.22),
                        .clear,
                        StudyTheme.accent.opacity(0.18)
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )

                Rectangle()
                    .fill(.ultraThinMaterial.opacity(0.45))
            }
        }
        .ignoresSafeArea()
    }
}

struct GlassCardModifier: ViewModifier {
    var radius: CGFloat = StudyTheme.cornerRadius
    var tint: Color = .white
    var interactive = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        if #available(iOS 26.0, *) {
            content
                .padding(16)
                .background(StudyTheme.glassFill, in: shape)
                .overlay(shape.strokeBorder(StudyTheme.glassStroke, lineWidth: 0.8))
                .shadow(color: .black.opacity(0.16), radius: 22, x: 0, y: 14)
                .glassEffect(.regular.tint(tint.opacity(0.16)).interactive(interactive), in: shape)
        } else {
            content
                .padding(16)
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(StudyTheme.glassStroke, lineWidth: 0.8))
                .shadow(color: .black.opacity(0.13), radius: 18, x: 0, y: 12)
        }
    }
}

extension View {
    func glassCard(
        radius: CGFloat = StudyTheme.cornerRadius,
        tint: Color = .white,
        interactive: Bool = false
    ) -> some View {
        modifier(GlassCardModifier(radius: radius, tint: tint, interactive: interactive))
    }

    @ViewBuilder
    func liquidButtonStyle(prominent: Bool = false, tint: Color = StudyTheme.primary) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent).tint(tint)
            } else {
                self.buttonStyle(.glass).tint(tint)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent).tint(tint)
            } else {
                self.buttonStyle(.bordered).tint(tint)
            }
        }
    }

    func clearListSurface() -> some View {
        self
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
    }
}

struct MetricCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle().fill(color.opacity(0.16))
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(color)
            }
            .frame(width: 36, height: 36)

            Text(value)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(StudyTheme.deepInk)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 24, tint: color)
    }
}

struct SectionHeaderRow: View {
    let title: String
    let subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(StudyTheme.deepInk)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FavoriteBadge: View {
    var body: some View {
        Image(systemName: "star.fill")
            .foregroundStyle(.yellow)
            .font(.caption.weight(.bold))
            .frame(width: 30, height: 30)
            .glassCard(radius: 15, tint: .yellow)
    }
}

struct DeckRowCard: View {
    let deck: StudyDeck

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(deck.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(StudyTheme.deepInk)
                    Text(deck.subject)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if deck.isFavorite { FavoriteBadge() }
            }

            HStack(spacing: 7) {
                InfoPill(icon: "square.stack.3d.up", text: "\(deck.cards.count)")
                InfoPill(icon: "clock.badge.exclamationmark", text: "\(deck.dueCount)")
                InfoPill(icon: "chart.line.uptrend.xyaxis", text: "\(Int(deck.retentionRate * 100))%")
            }
        }
        .glassCard(radius: 26, tint: deck.isFavorite ? .yellow : StudyTheme.primary, interactive: true)
    }
}

struct InfoPill: View {
    let icon: String
    let text: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(StudyTheme.deepInk.opacity(0.78))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.white.opacity(0.36), in: Capsule())
    }
}

struct LiquidTextField: View {
    let title: String
    @Binding var text: String
    var axis: Axis = .horizontal
    var lineLimit: ClosedRange<Int>? = nil

    var body: some View {
        if let lineLimit {
            baseField.lineLimit(lineLimit)
        } else {
            baseField
        }
    }

    private var baseField: some View {
        TextField(title, text: $text, axis: axis)
            .font(.body)
            .foregroundStyle(StudyTheme.deepInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(.white.opacity(0.36), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.42), lineWidth: 0.8)
            )
    }
}

struct LiquidHero: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(StudyTheme.deepInk)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .glassCard(radius: 30, tint: tint)
    }
}

struct MilestoneRibbon: View {
    let milestone: StreakMilestone
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: milestone.icon)
                .font(.headline.weight(.bold))
                .foregroundStyle(milestone.tint)
                .frame(width: 38, height: 38)
                .background(milestone.tint.opacity(0.14), in: Circle())
                .scaleEffect(pulse ? 1.08 : 0.96)

            VStack(alignment: .leading, spacing: 3) {
                Text(milestone.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(StudyTheme.deepInk)
                Text(milestone.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(milestone.days)d")
                .font(.caption.weight(.bold))
                .foregroundStyle(milestone.tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.white.opacity(0.38), in: Capsule())
        }
        .glassCard(radius: 24, tint: milestone.tint)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct CelebrationBurst: View {
    let tint: Color
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { index in
                Circle()
                    .fill(color(for: index))
                    .frame(width: index.isMultiple(of: 3) ? 9 : 6, height: index.isMultiple(of: 3) ? 9 : 6)
                    .offset(x: animate ? xOffset(for: index) : 0, y: animate ? yOffset(for: index) : 0)
                    .opacity(animate ? 0 : 1)
                    .scaleEffect(animate ? 0.45 : 1.15)
                    .animation(.easeOut(duration: 1.25).delay(Double(index) * 0.015), value: animate)
            }
        }
        .allowsHitTesting(false)
        .onAppear { animate = true }
    }

    private func color(for index: Int) -> Color {
        switch index % 4 {
        case 0: return tint
        case 1: return StudyTheme.accent
        case 2: return .yellow
        default: return StudyTheme.primary
        }
    }

    private func xOffset(for index: Int) -> CGFloat {
        let angle = Double(index) / 18.0 * Double.pi * 2.0
        return CGFloat(cos(angle) * 145)
    }

    private func yOffset(for index: Int) -> CGFloat {
        let angle = Double(index) / 18.0 * Double.pi * 2.0
        return CGFloat(sin(angle) * 145)
    }
}
