import SwiftUI

enum AppTheme {
    static let skyTop = Color(red: 0.04, green: 0.09, blue: 0.19)
    static let skyBottom = Color(red: 0.09, green: 0.24, blue: 0.42)
    static let oceanTop = Color(red: 0.31, green: 0.59, blue: 0.84)
    static let oceanBottom = Color(red: 0.13, green: 0.35, blue: 0.60)

    static let border = Color.white.opacity(0.22)
    static let borderStrong = Color.white.opacity(0.82)
    static let mapShadow = Color.black.opacity(0.22)
    static let highlightGlow = Color.white.opacity(0.78)
    static let targetGlow = Color(red: 1.0, green: 0.86, blue: 0.34).opacity(0.9)
    static let wrongGlow = Color(red: 0.98, green: 0.44, blue: 0.47).opacity(0.85)

    static let overlayBackground = Color(red: 0.16, green: 0.29, blue: 0.48).opacity(0.82)
    static let overlayStrong = Color.white.opacity(0.26)
    static let overlayStroke = Color.white.opacity(0.24)
    static let cardShadow = Color.black.opacity(0.22)
    static let chip = Color.white.opacity(0.14)

    static let title = Color.white
    static let subtitle = Color.white.opacity(0.80)
    static let muted = Color.white.opacity(0.66)

    static let bottomCard = Color(red: 0.965, green: 0.978, blue: 1.0)
    static let bottomCardText = Color(red: 0.09, green: 0.13, blue: 0.24)
    static let bottomCardMuted = Color(red: 0.34, green: 0.40, blue: 0.53)

    static let primaryButton = Color(red: 0.99, green: 0.87, blue: 0.42)
    static let primaryButtonText = Color(red: 0.12, green: 0.16, blue: 0.25)
    static let secondaryButton = Color.white.opacity(0.15)

    static let success = Color(red: 0.42, green: 0.82, blue: 0.55)
    static let warning = Color(red: 1.0, green: 0.82, blue: 0.32)
    static let error = Color(red: 0.99, green: 0.48, blue: 0.50)

    static let capitalDot = Color.white.opacity(0.94)
    static let capitalSelected = Color(red: 1.0, green: 0.89, blue: 0.36)
    static let capitalStroke = Color(red: 0.06, green: 0.12, blue: 0.24).opacity(0.75)

    static let pageBackground = LinearGradient(
        colors: [skyTop, skyBottom],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let oceanBackground = LinearGradient(
        colors: [oceanTop, oceanBottom],
        startPoint: .top,
        endPoint: .bottom
    )
}
