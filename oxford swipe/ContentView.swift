//
//  ContentView.swift
//  oxford swipe
//
//  Created by Yiğit on 28.02.2026.
//

import SwiftUI
import Combine

struct ContentView: View {
    @StateObject private var session = LearningSessionStore()
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            LearnSwipeView(
                session: session,
                onGoReview: { selectedTab = 1 }
            )
                .tag(0)
                .tabItem {
                    Label("Learn", systemImage: "rectangle.stack.fill")
                }

            ReviewSwipeView(
                session: session,
                onGoLearn: { selectedTab = 0 }
            )
                .tag(1)
                .tabItem {
                    Label("Review", systemImage: "repeat.circle.fill")
                }
        }
    }
}

private struct LearnSwipeView: View {
    @ObservedObject var session: LearningSessionStore
    let onGoReview: () -> Void

    @State private var offset: CGSize = .zero

    private let swipeThreshold: CGFloat = 90

    var body: some View {
        ZStack {
            AppPalette.background.ignoresSafeArea()

            VStack(spacing: 20) {
                HeaderView(
                    title: "Word Cards",
                    subtitle: "Swipe right: I know  •  Swipe left: I don't know"
                )
                .padding(.top, 8)

                DailyGoalPickerView(
                    goal: session.dailyGoal,
                    options: session.goalOptions,
                    onSelectGoal: { newGoal in
                        session.updateDailyGoal(newGoal)
                        offset = .zero
                    }
                )

                ScoreChipsView(
                    leadingTitle: "Known",
                    leadingValue: session.knownCount,
                    trailingTitle: "Unknown",
                    trailingValue: session.unknownCount
                )

                Spacer(minLength: 10)

                if let word = session.currentLearnWord {
                    SwipeCardView(
                        english: word.english,
                        turkish: word.turkish,
                        hintText: "Level \(word.level)",
                        offset: offset
                    )
                    .gesture(
                        DragGesture()
                            .onChanged { gesture in
                                offset = gesture.translation
                            }
                            .onEnded { _ in
                                handleLearnSwipe(for: word)
                            }
                    )
                } else {
                    CompletionCardView(
                        title: "Deck completed",
                        subtitle: "Great work. Your daily cards are now ready in Review.",
                        buttonTitle: "Go to Review",
                        action: onGoReview
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom) {
            ProgressBarView(
                current: session.learnProgress,
                total: session.learnTotal
            )
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Color.black.opacity(0.001))
        }
    }

    private func handleLearnSwipe(for word: WordCard) {
        if offset.width > swipeThreshold {
            withAnimation(.easeInOut(duration: 0.2)) {
                session.recordLearnSwipe(for: word, known: true)
                offset = .zero
            }
            return
        }

        if offset.width < -swipeThreshold {
            withAnimation(.easeInOut(duration: 0.2)) {
                session.recordLearnSwipe(for: word, known: false)
                offset = .zero
            }
            return
        }

        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
            offset = .zero
        }
    }
}

private struct ReviewSwipeView: View {
    @ObservedObject var session: LearningSessionStore
    let onGoLearn: () -> Void

    @State private var offset: CGSize = .zero

    private let swipeThreshold: CGFloat = 90

    var body: some View {
        ZStack {
            AppPalette.background.ignoresSafeArea()

            VStack(spacing: 20) {
                HeaderView(
                    title: "Review Mode",
                    subtitle: "Swipe left: reveal Turkish  •  Swipe right: next word"
                )
                .padding(.top, 8)

                Spacer(minLength: 10)

                if let word = session.currentReviewWord {
                    ReviewCardView(
                        english: word.english,
                        turkish: word.turkish,
                        showTurkish: session.showReviewTurkish,
                        offset: offset
                    )
                    .gesture(
                        DragGesture()
                            .onChanged { gesture in
                                offset = gesture.translation
                            }
                            .onEnded { _ in
                                handleReviewSwipe()
                            }
                    )
                } else {
                    CompletionCardView(
                        title: session.reviewTotal == 0 ? "Review locked" : "Review completed",
                        subtitle: session.reviewTotal == 0
                            ? "Finish today's Learn deck first. Only learned cards appear here."
                            : "Nice. You reviewed today's learned words.",
                        buttonTitle: session.reviewTotal == 0 ? "Back to Learn" : "Start new day",
                        action: {
                            if session.reviewTotal == 0 {
                                onGoLearn()
                            } else {
                                session.startNewDay()
                                onGoLearn()
                            }
                        }
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom) {
            ProgressBarView(
                current: session.reviewProgress,
                total: session.reviewTotal
            )
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 8)
            .background(Color.black.opacity(0.001))
        }
    }

    private func handleReviewSwipe() {
        if offset.width > swipeThreshold {
            withAnimation(.easeInOut(duration: 0.2)) {
                session.goToNextReviewWord()
                offset = .zero
            }
            return
        }

        if offset.width < -swipeThreshold {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                session.showReviewTurkish = true
                offset = .zero
            }
            return
        }

        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
            offset = .zero
        }
    }
}

private struct SwipeCardView: View {
    let english: String
    let turkish: String
    let hintText: String
    let offset: CGSize

    private var rotation: Double {
        Double(offset.width / 18)
    }

    private var dynamicMinHeight: CGFloat {
        let screenHeight = UIScreen.main.bounds.height
        return min(max(screenHeight * 0.5, 330), 430)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("EN")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
            Text(english)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(AppPalette.primaryText)

            Divider().overlay(AppPalette.divider)

            Text("TR")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
            Text(turkish)
                .font(.title2.weight(.semibold))
                .foregroundStyle(AppPalette.primaryText)

            Text(hintText)
                .font(.footnote)
                .foregroundStyle(AppPalette.secondaryText)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, minHeight: dynamicMinHeight, alignment: .topLeading)
        .padding(24)
        .background(AppPalette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(AppPalette.cardStroke, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 25, y: 12)
        .offset(x: offset.width, y: offset.height * 0.25)
        .rotationEffect(.degrees(rotation))
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: offset)
    }
}

private struct ReviewCardView: View {
    let english: String
    let turkish: String
    let showTurkish: Bool
    let offset: CGSize

    private var rotation: Double {
        Double(offset.width / 18)
    }

    private var dynamicMinHeight: CGFloat {
        let screenHeight = UIScreen.main.bounds.height
        return min(max(screenHeight * 0.46, 300), 400)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("EN")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)
            Text(english)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(AppPalette.primaryText)

            Divider().overlay(AppPalette.divider)

            if showTurkish {
                Text("TR")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.secondaryText)
                Text(turkish)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppPalette.primaryText)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                Text("Swipe left to reveal the Turkish meaning")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppPalette.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, minHeight: dynamicMinHeight, alignment: .topLeading)
        .padding(24)
        .background(AppPalette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(AppPalette.cardStroke, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 25, y: 12)
        .offset(x: offset.width, y: offset.height * 0.25)
        .rotationEffect(.degrees(rotation))
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: offset)
        .animation(.spring(response: 0.28, dampingFraction: 0.9), value: showTurkish)
    }
}

private struct HeaderView: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(AppPalette.primaryText)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(AppPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }
}

private struct ScoreChipsView: View {
    let leadingTitle: String
    let leadingValue: Int
    let trailingTitle: String
    let trailingValue: Int

    var body: some View {
        HStack(spacing: 12) {
            StatChip(title: leadingTitle, value: leadingValue, tint: AppPalette.positive)
            StatChip(title: trailingTitle, value: trailingValue, tint: AppPalette.negative)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct StatChip: View {
    let title: String
    let value: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(tint)
                .frame(width: 10, height: 10)
            Text("\(title): \(value)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppPalette.primaryText)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(AppPalette.chipBackground)
        .clipShape(Capsule())
    }
}

private struct ProgressBarView: View {
    let current: Int
    let total: Int

    private var progress: Double {
        guard total > 0 else { return 0 }
        return Double(current) / Double(total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Progress \(current)/\(total)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(AppPalette.progressTrack)

                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(AppPalette.progressFill)
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 10)
        }
    }
}

private struct CompletionCardView: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let action: () -> Void

    private var dynamicMinHeight: CGFloat {
        let screenHeight = UIScreen.main.bounds.height
        return min(max(screenHeight * 0.4, 280), 360)
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 32))
                .foregroundStyle(AppPalette.accent)

            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(AppPalette.primaryText)

            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(AppPalette.secondaryText)
                .multilineTextAlignment(.center)

            Button(action: action) {
                Text(buttonTitle)
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            .background(AppPalette.accent)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, minHeight: dynamicMinHeight)
        .padding(24)
        .background(AppPalette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(AppPalette.cardStroke, lineWidth: 1)
        )
    }
}

private struct DailyGoalPickerView: View {
    let goal: Int
    let options: [Int]
    let onSelectGoal: (Int) -> Void

    var body: some View {
        HStack {
            Text("Daily Goal")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppPalette.secondaryText)

            Spacer()

            Menu {
                ForEach(options, id: \.self) { option in
                    Button(option == goal ? "\(option) ✓" : "\(option)") {
                        onSelectGoal(option)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("\(goal) words")
                        .font(.footnote.weight(.semibold))
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(AppPalette.chipBackground)
                .clipShape(Capsule())
            }
            .foregroundStyle(AppPalette.primaryText)
        }
    }
}

final class LearningSessionStore: ObservableObject {
    @Published var dailyGoal: Int = 100
    @Published private(set) var learnDeck: [WordCard] = []
    @Published private(set) var reviewDeck: [WordCard] = []
    @Published private(set) var knownCount = 0
    @Published private(set) var unknownCount = 0
    @Published private(set) var learnProgress = 0
    @Published private(set) var reviewProgress = 0
    @Published var showReviewTurkish = false
    @Published private(set) var streakCount = 0

    let goalOptions = [25, 50, 100, 150, 200, 300]

    private let allWords: [WordCard]
    private var unknownReviewBuffer: [WordCard] = []
    private var knownReviewBuffer: [WordCard] = []
    private let defaults = UserDefaults.standard
    private let dailyGoalKey = "oxford_daily_goal"
    private let streakKey = "oxford_streak_count"
    private let lastCompletionKey = "oxford_last_completion_date"

    init() {
        self.allWords = OxfordDataLoader.loadWordCards()
        let savedGoal = defaults.integer(forKey: dailyGoalKey)
        if savedGoal > 0 {
            dailyGoal = savedGoal
        }
        dailyGoal = min(dailyGoal, max(allWords.count, 1))
        streakCount = defaults.integer(forKey: streakKey)
        startNewDay()
    }

    var learnTotal: Int { learnDeck.count }
    var reviewTotal: Int { reviewDeck.count }
    var isTodayCompleted: Bool {
        guard let last = defaults.object(forKey: lastCompletionKey) as? TimeInterval else { return false }
        return Calendar.current.isDateInToday(Date(timeIntervalSince1970: last))
    }

    var currentLearnWord: WordCard? {
        guard learnProgress < learnDeck.count else { return nil }
        return learnDeck[learnProgress]
    }

    var currentReviewWord: WordCard? {
        guard reviewProgress < reviewDeck.count else { return nil }
        return reviewDeck[reviewProgress]
    }

    func updateDailyGoal(_ newGoal: Int) {
        dailyGoal = max(1, min(newGoal, max(allWords.count, 1)))
        defaults.set(dailyGoal, forKey: dailyGoalKey)
        startNewDay()
    }

    func startNewDay() {
        let target = min(dailyGoal, allWords.count)
        learnDeck = OxfordDeckBuilder.makeLearnDeck(from: allWords, size: target)
        reviewDeck = []
        unknownReviewBuffer = []
        knownReviewBuffer = []
        knownCount = 0
        unknownCount = 0
        learnProgress = 0
        reviewProgress = 0
        showReviewTurkish = false
    }

    func recordLearnSwipe(for word: WordCard, known: Bool) {
        guard currentLearnWord?.id == word.id else { return }

        if known {
            knownCount += 1
            knownReviewBuffer.append(word)
        } else {
            unknownCount += 1
            unknownReviewBuffer.append(word)
        }

        learnProgress += 1

        if learnProgress == learnDeck.count {
            // Review only contains cards seen in Learn.
            // Unknown words are prioritized first in review.
            reviewDeck = unknownReviewBuffer.shuffled() + knownReviewBuffer.shuffled()
            reviewProgress = 0
            showReviewTurkish = false
        }
    }

    func goToNextReviewWord() {
        guard reviewProgress < reviewDeck.count else { return }
        reviewProgress += 1
        showReviewTurkish = false

        if reviewProgress == reviewDeck.count, !reviewDeck.isEmpty {
            registerDailyCompletion()
            objectWillChange.send()
        }
    }

    private func registerDailyCompletion() {
        let calendar = Calendar.current
        let now = Date()
        let lastRaw = defaults.object(forKey: lastCompletionKey) as? TimeInterval
        let lastDate = lastRaw.map { Date(timeIntervalSince1970: $0) }

        if let lastDate, calendar.isDate(lastDate, inSameDayAs: now) {
            return
        }

        if let lastDate,
           let diff = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastDate), to: calendar.startOfDay(for: now)).day,
           diff == 1 {
            streakCount += 1
        } else {
            streakCount = 1
        }

        defaults.set(streakCount, forKey: streakKey)
        defaults.set(now.timeIntervalSince1970, forKey: lastCompletionKey)
    }
}

private enum AppPalette {
    static let background = LinearGradient(
        colors: [
            Color(red: 0.06, green: 0.09, blue: 0.16),
            Color(red: 0.11, green: 0.16, blue: 0.26),
            Color(red: 0.15, green: 0.20, blue: 0.32)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cardBackground = LinearGradient(
        colors: [
            Color.white.opacity(0.18),
            Color.white.opacity(0.08)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let chipBackground = Color.white.opacity(0.14)
    static let cardStroke = Color.white.opacity(0.25)
    static let divider = Color.white.opacity(0.18)
    static let progressTrack = Color.white.opacity(0.16)
    static let progressFill = LinearGradient(
        colors: [Color(red: 0.34, green: 0.64, blue: 1.0), Color(red: 0.62, green: 0.45, blue: 1.0)],
        startPoint: .leading,
        endPoint: .trailing
    )
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.74)
    static let accent = Color(red: 0.34, green: 0.64, blue: 1.0)
    static let positive = Color(red: 0.35, green: 0.86, blue: 0.53)
    static let negative = Color(red: 1.0, green: 0.48, blue: 0.54)
}

#Preview {
    ContentView()
}
