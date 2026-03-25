import CoreGraphics
import Foundation
import SwiftUI

struct CountryFeature: Identifiable, Equatable {
    struct Ring: Equatable {
        let points: [CGPoint]
    }

    struct Polygon: Equatable {
        let rings: [Ring]
    }

    let id: String
    let area: CGFloat
    let boundingBox: CGRect
    let colorHex: String
    let flagAssetPath: String
    let capitalName: String
    let capitalPoint: CGPoint?
    let polygons: [Polygon]

    var localizedName: String {
        let locale = Locale(identifier: "lv_LV")
        return locale.localizedString(forRegionCode: id) ?? id
    }

    var displayColor: Color {
        Color(hex: colorHex) ?? .mint
    }

    var isQuizSelectable: Bool {
        let maxDimension = max(boundingBox.width, boundingBox.height)
        let minDimension = min(boundingBox.width, boundingBox.height)
        return maxDimension >= 0.004 && minDimension >= 0.0012 && area >= 0.0000015
    }
}

enum AppMode: Equatable {
    case home
    case explore
    case quiz
    case results
}

enum QuizScope: String, CaseIterable, Equatable, Identifiable {
    case europe
    case world

    var id: String { rawValue }

    var title: String {
        switch self {
        case .europe: "Eiropa"
        case .world: "Visa pasaule"
        }
    }
}

enum QuizSessionLength: String, CaseIterable, Equatable, Identifiable {
    case five
    case ten
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .five: "5"
        case .ten: "10"
        case .all: "Visas"
        }
    }

    var limit: Int? {
        switch self {
        case .five: 5
        case .ten: 10
        case .all: nil
        }
    }
}

enum QuizAttemptFeedback: Equatable {
    case idle
    case incorrect(countryCode: String, attempt: Int, revealHint: Bool)
    case success(countryCode: String, pointsAwarded: Int, totalScore: Int)
    case completed
}

struct QuizSession: Equatable {
    let scope: QuizScope
    let length: QuizSessionLength
    private(set) var countryCodes: [String]
    private(set) var currentIndex: Int = 0
    private(set) var incorrectAttempts: Int = 0
    private(set) var score: Int = 0
    private(set) var currentStreak: Int = 0
    private(set) var bestStreak: Int = 0
    private(set) var totalMistakes: Int = 0
    private(set) var feedback: QuizAttemptFeedback = .idle

    init(scope: QuizScope, length: QuizSessionLength, countryCodes: [String]) {
        self.scope = scope
        self.length = length
        self.countryCodes = countryCodes
    }

    var currentCountryCode: String? {
        guard currentIndex < countryCodes.count else { return nil }
        return countryCodes[currentIndex]
    }

    var completedCount: Int {
        min(currentIndex, countryCodes.count)
    }

    var totalCount: Int {
        countryCodes.count
    }

    var isFinished: Bool {
        currentCountryCode == nil
    }

    var shouldRevealHint: Bool {
        incorrectAttempts >= 5
    }

    mutating func registerTap(countryCode: String?) -> QuizAttemptFeedback {
        guard let currentCountryCode else {
            feedback = .completed
            return feedback
        }

        guard let countryCode, countryCode == currentCountryCode else {
            incorrectAttempts += 1
            totalMistakes += 1
            currentStreak = 0
            feedback = .incorrect(
                countryCode: countryCode ?? "",
                attempt: incorrectAttempts,
                revealHint: incorrectAttempts >= 5
            )
            return feedback
        }

        let awardedPoints = pointsForCurrentAnswer()
        score += awardedPoints
        currentStreak += 1
        bestStreak = max(bestStreak, currentStreak)
        incorrectAttempts = 0
        feedback = .success(
            countryCode: currentCountryCode,
            pointsAwarded: awardedPoints,
            totalScore: score
        )
        return feedback
    }

    mutating func advanceAfterSuccess() {
        guard case .success = feedback else { return }
        currentIndex += 1
        feedback = currentCountryCode == nil ? .completed : .idle
    }

    static func make(
        scope: QuizScope,
        length: QuizSessionLength,
        features: [CountryFeature]
    ) -> QuizSession {
        let availableFeatures = CountryRegion.features(for: scope, in: features)
        let countryCodes = weightedCountryCodes(
            from: availableFeatures,
            scope: scope,
            limit: length.limit
        )

        return QuizSession(scope: scope, length: length, countryCodes: countryCodes)
    }

    var starRating: Int {
        guard totalCount > 0 else { return 0 }
        let ratio = Double(score) / Double(Self.maximumPossibleScore(for: totalCount))
        switch ratio {
        case 0.92...: return 5
        case 0.78...: return 4
        case 0.62...: return 3
        case 0.45...: return 2
        default: return 1
        }
    }

    private func pointsForCurrentAnswer() -> Int {
        let accuracyPoints = max(60, 140 - (incorrectAttempts * 30))
        let streakBonus = min(currentStreak, 5) * 10
        return accuracyPoints + streakBonus
    }

    private static func maximumPossibleScore(for questionCount: Int) -> Int {
        guard questionCount > 0 else { return 0 }
        return (0..<questionCount).reduce(0) { partialResult, index in
            partialResult + 140 + (min(index, 5) * 10)
        }
    }

    private static func weightedCountryCodes(
        from features: [CountryFeature],
        scope: QuizScope,
        limit: Int?
    ) -> [String] {
        guard !features.isEmpty else { return [] }

        let targetCount = min(limit ?? features.count, features.count)
        let maxArea = features.map(\.area).max() ?? 1
        var pool = features
        var result: [String] = []

        while !pool.isEmpty, result.count < targetCount {
            let weightedPool = pool.map { feature in
                (feature, quizWeight(for: feature, scope: scope, maxArea: maxArea))
            }
            let totalWeight = weightedPool.reduce(0) { $0 + $1.1 }
            var draw = Double.random(in: 0..<max(totalWeight, 0.0001))
            var chosenIndex = 0

            for (index, (_, weight)) in weightedPool.enumerated() {
                draw -= weight
                if draw <= 0 {
                    chosenIndex = index
                    break
                }
            }

            result.append(pool.remove(at: chosenIndex).id)
        }

        return result
    }

    static func quizWeight(for feature: CountryFeature, scope: QuizScope, maxArea: CGFloat) -> Double {
        let normalizedArea = max(0.12, min(1.0, sqrt(feature.area / max(maxArea, 0.0001))))
        let sizeWeight = 0.8 + (Double(normalizedArea) * 2.1)
        let europeBoost = CountryRegion.isEuropean(feature.id) ? (scope == .world ? 1.9 : 1.2) : 1.0
        return sizeWeight * europeBoost
    }
}

enum CountryRegion {
    private static let europeCodes: Set<String> = [
        "AD", "AL", "AT", "AX", "BA", "BE", "BG", "BY", "CH", "CY", "CZ", "DE", "DK",
        "EE", "ES", "FI", "FO", "FR", "GB", "GG", "GI", "GR", "HR", "HU", "IE", "IM",
        "IS", "IT", "JE", "LI", "LT", "LU", "LV", "MC", "MD", "ME", "MK", "MT", "NL",
        "NO", "PL", "PT", "RO", "RS", "RU", "SE", "SI", "SJ", "SK", "SM", "TR", "UA",
        "VA", "XK"
    ]

    static func countryCodes(for scope: QuizScope, in countries: [CountryFeature]) -> [String] {
        self.features(for: scope, in: countries).map(\.id)
    }

    static func features(for scope: QuizScope, in countries: [CountryFeature]) -> [CountryFeature] {
        switch scope {
        case .world:
            return countries.filter(\.isQuizSelectable)
        case .europe:
            return countries.filter { europeCodes.contains($0.id) && $0.isQuizSelectable }
        }
    }

    static func isEuropean(_ code: String) -> Bool {
        europeCodes.contains(code)
    }
}

struct CountryCollection: Equatable {
    let mapAspect: CGFloat
    let features: [CountryFeature]

    static func decode(from data: Data, stylesData: Data) throws -> CountryCollection {
        let payload = try JSONDecoder().decode(CompactCollection.self, from: data)
        let styles = try JSONDecoder().decode([String: CountryStyle].self, from: stylesData)
        let features = payload.features.map { feature in
            let style = styles[feature.id] ?? .fallback
            return CountryFeature(
                id: feature.id,
                area: CGFloat(feature.area),
                boundingBox: CGRect(
                    x: feature.bbox[0],
                    y: feature.bbox[1],
                    width: feature.bbox[2] - feature.bbox[0],
                    height: feature.bbox[3] - feature.bbox[1]
                ),
                colorHex: style.color,
                flagAssetPath: style.flag,
                capitalName: feature.capital,
                capitalPoint: feature.capitalPoint.map { CGPoint(x: $0[0], y: $0[1]) },
                polygons: feature.polygons.map { polygon in
                    CountryFeature.Polygon(
                        rings: polygon.map { ring in
                            CountryFeature.Ring(
                                points: ring.map { CGPoint(x: $0[0], y: $0[1]) }
                            )
                        }
                    )
                }
            )
        }
        return CountryCollection(mapAspect: CGFloat(payload.mapAspect), features: features)
    }
}

private struct CompactCollection: Decodable {
    let mapAspect: Double
    let features: [CompactFeature]
}

private struct CompactFeature: Decodable {
    let id: String
    let area: Double
    let bbox: [CGFloat]
    let capital: String
    let capitalPoint: [CGFloat]?
    let polygons: [[[[CGFloat]]]]
}

private struct CountryStyle: Decodable {
    let color: String
    let flag: String

    static let fallback = CountryStyle(color: "#8DD3C7", flag: "")
}

private extension Color {
    init?(hex: String) {
        let normalized = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard normalized.count == 6, let value = UInt64(normalized, radix: 16) else {
            return nil
        }

        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
