import Foundation
import SwiftUI
import AudioToolbox

@MainActor
final class CountryMapStore: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready(CountryCollection)
        case failed(String)
    }

    @Published private(set) var phase: Phase = .loading

    init() {
        Task {
            await load()
        }
    }

    func load() async {
        do {
            let collection = try await Task.detached(priority: .userInitiated) {
                let bundle = Bundle.main
                guard let countriesURL = bundle.url(forResource: "countries.min", withExtension: "json"),
                      let stylesURL = bundle.url(forResource: "country-styles", withExtension: "json") else {
                    throw CountryMapStoreError.missingResource
                }

                let countriesData = try Data(contentsOf: countriesURL)
                let stylesData = try Data(contentsOf: stylesURL)
                return try CountryCollection.decode(from: countriesData, stylesData: stylesData)
            }.value

            phase = .ready(collection)
        } catch {
            phase = .failed("Kartes dati nav pieejami.")
        }
    }
}

enum CountryMapStoreError: Error {
    case missingResource
}

struct UserPreferences: Equatable {
    var audioEnabled = true
    var capitalDotsEnabled = true
    var defaultQuizScope: QuizScope = .europe
    var defaultQuizLength: QuizSessionLength = .five
    var hasSeenCoachmark = false
}

@MainActor
final class UserPreferencesStore: ObservableObject {
    @Published private(set) var preferences: UserPreferences

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.preferences = UserPreferencesStore.load(from: userDefaults)
    }

    func setAudioEnabled(_ isEnabled: Bool) {
        preferences.audioEnabled = isEnabled
        save()
    }

    func setCapitalDotsEnabled(_ isEnabled: Bool) {
        preferences.capitalDotsEnabled = isEnabled
        save()
    }

    func setDefaultQuizScope(_ scope: QuizScope) {
        preferences.defaultQuizScope = scope
        save()
    }

    func setDefaultQuizLength(_ length: QuizSessionLength) {
        preferences.defaultQuizLength = length
        save()
    }

    func markCoachmarkSeen() {
        preferences.hasSeenCoachmark = true
        save()
    }

    private func save() {
        userDefaults.set(preferences.audioEnabled, forKey: Keys.audioEnabled)
        userDefaults.set(preferences.capitalDotsEnabled, forKey: Keys.capitalDotsEnabled)
        userDefaults.set(preferences.defaultQuizScope.rawValue, forKey: Keys.defaultQuizScope)
        userDefaults.set(preferences.defaultQuizLength.rawValue, forKey: Keys.defaultQuizLength)
        userDefaults.set(preferences.hasSeenCoachmark, forKey: Keys.hasSeenCoachmark)
    }

    private static func load(from userDefaults: UserDefaults) -> UserPreferences {
        var preferences = UserPreferences()
        if userDefaults.object(forKey: Keys.audioEnabled) != nil {
            preferences.audioEnabled = userDefaults.bool(forKey: Keys.audioEnabled)
        }
        if userDefaults.object(forKey: Keys.capitalDotsEnabled) != nil {
            preferences.capitalDotsEnabled = userDefaults.bool(forKey: Keys.capitalDotsEnabled)
        }
        if let rawScope = userDefaults.string(forKey: Keys.defaultQuizScope),
           let scope = QuizScope(rawValue: rawScope) {
            preferences.defaultQuizScope = scope
        }
        if let rawLength = userDefaults.string(forKey: Keys.defaultQuizLength),
           let length = QuizSessionLength(rawValue: rawLength) {
            preferences.defaultQuizLength = length
        }
        if userDefaults.object(forKey: Keys.hasSeenCoachmark) != nil {
            preferences.hasSeenCoachmark = userDefaults.bool(forKey: Keys.hasSeenCoachmark)
        }
        return preferences
    }

    private enum Keys {
        static let audioEnabled = "preferences.audioEnabled"
        static let capitalDotsEnabled = "preferences.capitalDotsEnabled"
        static let defaultQuizScope = "preferences.defaultQuizScope"
        static let defaultQuizLength = "preferences.defaultQuizLength"
        static let hasSeenCoachmark = "preferences.hasSeenCoachmark"
    }
}

struct LeaderboardEntry: Codable, Equatable, Identifiable {
    let id: UUID
    let title: String
    let score: Int
    let stars: Int
    let correctAnswers: Int
    let totalQuestions: Int
    let bestStreak: Int
    let createdAt: Date
}

@MainActor
final class LeaderboardStore: ObservableObject {
    @Published private(set) var entries: [LeaderboardEntry]

    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.entries = Self.load(from: userDefaults, decoder: decoder)
    }

    @discardableResult
    func add(entry: LeaderboardEntry) -> [LeaderboardEntry] {
        let updatedEntries = ([entry] + entries)
            .sorted {
                if $0.score == $1.score {
                    return $0.createdAt > $1.createdAt
                }
                return $0.score > $1.score
            }
            .prefix(5)

        entries = Array(updatedEntries)
        save()
        return entries
    }

    private func save() {
        guard let data = try? encoder.encode(entries) else { return }
        userDefaults.set(data, forKey: Keys.entries)
    }

    private static func load(from userDefaults: UserDefaults, decoder: JSONDecoder) -> [LeaderboardEntry] {
        guard let data = userDefaults.data(forKey: Keys.entries),
              let entries = try? decoder.decode([LeaderboardEntry].self, from: data) else {
            return []
        }
        return entries
    }

    private enum Keys {
        static let entries = "leaderboard.entries"
    }
}

protocol AudioPlaybackService {
    func playSuccess()
    func playFailure()
    func stop()
}

final class GameSoundPlaybackService: AudioPlaybackService {
    // These are built-in iOS system sounds, used only as lightweight quiz feedback.
    private let successSoundID: SystemSoundID = 1113
    private let failureSoundID: SystemSoundID = 1053

    func playSuccess() {
        AudioServicesPlaySystemSound(successSoundID)
    }

    func playFailure() {
        AudioServicesPlaySystemSound(failureSoundID)
    }

    func stop() {
        // Built-in system sounds do not require teardown.
    }
}
