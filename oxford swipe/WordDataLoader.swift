import Foundation

struct WordCard: Identifiable, Hashable {
    let id = UUID()
    let english: String
    let turkish: String
    let level: String
}

private struct OxfordEntry: Decodable {
    let english: String
    let turkish: String
    let level: String
}

enum OxfordDataLoader {
    static func loadWordCards() -> [WordCard] {
        guard
            let url = Bundle.main.url(forResource: "Oxford3000Data", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let entries = try? JSONDecoder().decode([OxfordEntry].self, from: data)
        else {
            return fallback
        }

        let cards = entries.compactMap { entry -> WordCard? in
            let english = sanitizeEnglish(entry.english)
            guard !english.isEmpty else { return nil }

            let level = sanitizeLevel(entry.level)
            guard !level.isEmpty else { return nil }

            let turkish = sanitizeTurkish(entry.turkish)
            return WordCard(
                english: english,
                turkish: turkish.isEmpty ? "Translation pending" : turkish,
                level: level
            )
        }

        return cards.isEmpty ? fallback : cards
    }

    // The source PDF occasionally appends usage notes to the headword.
    private static func sanitizeEnglish(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let comma = value.firstIndex(of: ","), value.contains("indefinite article") {
            value = String(value[..<comma])
        }
        value = value.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return value
    }

    private static func sanitizeLevel(_ raw: String) -> String {
        let cleaned = raw.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = ["A1", "A2", "B1", "B2"]
        return allowed.contains(cleaned) ? cleaned : ""
    }

    private static func sanitizeTurkish(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        value = value.replacingOccurrences(
            of: #"(?<=[a-zığüşöçıİĞÜŞÖÇ])(?=[A-Z])"#,
            with: " ",
            options: .regularExpression
        )

        // If an English example sentence is glued to the translation,
        // trim from the first capitalized Latin token onwards.
        if let range = value.range(
            of: #"\s+[A-Z][A-Za-z']{1,}"#,
            options: .regularExpression
        ) {
            value = String(value[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let sentenceMarkers = [
            " He ", " She ", " They ", " We ", " I ", " This ", " That ", " There ", " You ", " It ", " The ",
            " Could ", " Would ", " Should ", " Can ", " Do ", " Did ", " Is ", " Are ", " Was ", " Were ",
            " What ", " When ", " Where ", " Why ", " How "
        ]
        for marker in sentenceMarkers {
            if let range = value.range(of: marker) {
                value = String(value[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }

        value = value.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        value = value.trimmingCharacters(in: CharacterSet(charactersIn: ",.- ").union(.whitespacesAndNewlines))
        return value
    }

    private static let fallback: [WordCard] = [
        WordCard(english: "resilient", turkish: "dayanikli", level: "B2"),
        WordCard(english: "acquire", turkish: "edinmek", level: "B2"),
        WordCard(english: "outcome", turkish: "sonuc", level: "B2"),
        WordCard(english: "fluent", turkish: "akici", level: "B1"),
        WordCard(english: "insight", turkish: "icgoru", level: "B2"),
        WordCard(english: "sustain", turkish: "surdurmek", level: "B2")
    ]
}

enum OxfordDeckBuilder {
    static func makeLearnDeck(from source: [WordCard], size: Int? = nil) -> [WordCard] {
        makeDeck(from: source, size: size, profile: .learn)
    }

    static func makeReviewDeck(from source: [WordCard], size: Int? = nil) -> [WordCard] {
        makeDeck(from: source, size: size, profile: .review)
    }

    private enum Profile {
        case learn
        case review
    }

    private static func makeDeck(from source: [WordCard], size: Int?, profile: Profile) -> [WordCard] {
        guard !source.isEmpty else { return source }
        let target = min(size ?? source.count, source.count)

        var buckets: [String: [WordCard]] = [
            "A1": source.filter { $0.level == "A1" }.shuffled(),
            "A2": source.filter { $0.level == "A2" }.shuffled(),
            "B1": source.filter { $0.level == "B1" }.shuffled(),
            "B2": source.filter { $0.level == "B2" }.shuffled()
        ]

        var indexes: [String: Int] = ["A1": 0, "A2": 0, "B1": 0, "B2": 0]
        var output: [WordCard] = []
        output.reserveCapacity(target)

        while output.count < target {
            let progress = Double(output.count) / Double(max(target, 1))
            let weightByLevel = stagedWeights(profile: profile, progress: progress)
            let selectedLevel = pickLevel(weights: weightByLevel, buckets: buckets, indexes: indexes)

            guard let level = selectedLevel else { break }
            guard let index = indexes[level], let cards = buckets[level], index < cards.count else { continue }

            output.append(cards[index])
            indexes[level] = index + 1
        }

        return output.shuffled()
    }

    private static func stagedWeights(profile: Profile, progress: Double) -> [String: Double] {
        switch profile {
        case .learn:
            if progress < 0.33 {
                return ["A1": 0.62, "A2": 0.26, "B1": 0.09, "B2": 0.03]
            } else if progress < 0.66 {
                return ["A1": 0.36, "A2": 0.34, "B1": 0.2, "B2": 0.1]
            } else {
                return ["A1": 0.2, "A2": 0.3, "B1": 0.3, "B2": 0.2]
            }
        case .review:
            return ["A1": 0.2, "A2": 0.3, "B1": 0.3, "B2": 0.2]
        }
    }

    private static func pickLevel(
        weights: [String: Double],
        buckets: [String: [WordCard]],
        indexes: [String: Int]
    ) -> String? {
        let available = weights.filter { level, _ in
            guard let cards = buckets[level], let index = indexes[level] else { return false }
            return index < cards.count
        }

        guard !available.isEmpty else { return nil }

        let total = available.values.reduce(0, +)
        let randomPoint = Double.random(in: 0..<max(total, 0.0001))
        var rolling = 0.0
        for (level, weight) in available {
            rolling += weight
            if randomPoint <= rolling {
                return level
            }
        }

        return available.keys.first
    }
}
