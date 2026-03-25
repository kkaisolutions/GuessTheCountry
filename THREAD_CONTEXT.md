# GuessTheCountry Thread Context

## Project

- Path: `/Users/kkaisolution/code/GuessTheCountry`
- Platform: iPhone-first SwiftUI iOS app
- Language: Latvian UI
- Purpose: child explores a custom offline political world map and plays a country-finding quiz
- Map stack: custom rendered offline geometry, not MapKit

## Core Architecture

- Main screen: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Views/ExploreMapView.swift`
- Map renderer: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Views/CountryMapCanvas.swift`
- Country model decoding: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Models/CountryFeature.swift`
- Country info card: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Views/CountryInfoCard.swift`
- Viewport zoom/pan state: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Models/MapViewportState.swift`
- Data loading: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Services/CountryMapStore.swift`
- Theme/colors: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/App/AppTheme.swift`

## Offline Data

- Country geometry bundle: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Resources/countries.min.json`
- Country style metadata: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Resources/country-styles.json`
- Offline flags: `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Resources/Flags/`

The app must stay fully offline at runtime.

## Current Product Behavior

- App opens to a home state over the map, not directly into exploration.
- Main actions:
  - `Atrodi valsti`
  - `Izpēti karti`
  - `Turpināt` appears only when a quiz session is unfinished.
- Explore mode:
  - user can pan and pinch-zoom the map
  - user can double-tap to zoom in
  - tapping a country shows a bottom learning card with:
    - country name in Latvian
    - offline PNG flag
    - capital name in Latvian
  - tapping empty space dismisses selection
- Quiz mode:
  - target country appears in a top overlay
  - score is shown live
  - correct answers show a success card with awarded points
  - after 5 incorrect taps, the map auto-focuses on the correct country with animation
  - very small countries that are not realistically tappable are excluded from quiz mode
- End of game:
  - quiz ends on a dedicated results state
  - result title format is `Luīze {dd.MM HH:mm}`
  - score, streak, stars, and top-5 leaderboard are shown
- Capital dots are shown by default and can be disabled in settings.
- A reset button appears when the map is not in its default view.

## Important Recent Fixes

### Geometry and data

- Replaced incomplete geometry with a regenerated offline bundle that includes:
  - `mapAspect`
  - complete country features
  - capital names
  - capital points
- France, Norway, and Kosovo were restored in offline resources.
- Missing flags were added:
  - `fr.png`
  - `no.png`
  - `xk.png`
- Capital names were localized to Latvian in the bundled data.

### Map interaction

- Very small-country selection was improved with hit halos.
- Remote false matches were reduced by tightening hit testing.
- The default view no longer starts from a fully zoomed-out world view.
- Initial framing is derived from Poland / Europe focus at runtime in `ExploreMapView`, not from fixed world-view defaults.
- The prior SwiftUI warning
  - `onChange(of: CGFloat) action tried to update multiple times per frame`
  was addressed by removing the per-frame `onChange` updates for drag and pinch in `CountryMapCanvas`.
- Quiz mode now excludes countries that are too small to be reliable tap targets at the supported zoom levels.
- After 5 incorrect taps in quiz mode, the viewport animates toward the correct country.

### Visual changes

- Ocean/water color is lighter than before.
- Overlay surfaces were darkened to improve readability.
- Bottom card is lighter and polished.
- Quiz success cards show awarded points.
- Home and results panels include the leaderboard presentation.

### Audio

- Spoken text-to-speech was removed.
- Audio is now limited to simple success/failure quiz sounds.
- Settings still expose an audio toggle, but it controls those sounds only.

### Quiz and persistence

- Quiz order is weighted random, not alphabetical.
- World quizzes favor European countries and larger countries.
- Scoring includes:
  - accuracy-based points
  - streak bonuses
  - star rating at the end
- Top 5 results persist locally in `UserDefaults`.

### App icon

- A custom atlas-style app icon set exists in:
  - `/Users/kkaisolution/code/GuessTheCountry/GuessTheCountry/Assets.xcassets/AppIcon.appiconset`
- The Xcode target now explicitly points to it via:
  - `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`
- If the old icon still appears on a simulator/device, delete the installed app and reinstall. That is likely icon caching, not a missing asset.

## Known Notes

- Some console messages seen in Simulator are likely Apple/Xcode noise, not app bugs:
  - `Failed to send CA Event for app launch measurements ...`
  - `IOSurfaceClientSetSurfaceNotify failed e00002c7`
- These are not currently treated as blockers.
- The app build and test-target build are passing, but simulator runtime QA is still necessary for final UX tuning.
- If a visual resource looks stale, reinstall the app because bundled JSON/images/icons may be cached by the installed app.

## Validation

Use this build command after changes:

```bash
xcodebuild -project GuessTheCountry.xcodeproj -scheme GuessTheCountry -destination 'generic/platform=iOS' -derivedDataPath /Users/kkaisolution/code/GuessTheCountry/.derivedData CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= build
```

## Constraints For Future Work

- Work only in `/Users/kkaisolution/code/GuessTheCountry`
- Inspect current implementation before major changes
- Preserve the offline-data approach
- Keep the app aligned with Apple platform guidelines
- Prioritize iPhone map usability:
  - zooming
  - panning
  - country selection accuracy
  - small-country discoverability
- If making visual changes, keep them intentional and high quality
- Before major edits, briefly explain what is being changed
- After changes, verify with `xcodebuild`

## Suggested Prompt For A New Thread

```text
Project path: /Users/kkaisolution/code/GuessTheCountry

Please read /Users/kkaisolution/code/GuessTheCountry/THREAD_CONTEXT.md first and then inspect the current implementation before making changes.

This is an iPhone-first SwiftUI iOS app in Latvian for children to learn country names on a custom offline world map. Preserve the offline approach. After changes, verify with xcodebuild.
```
