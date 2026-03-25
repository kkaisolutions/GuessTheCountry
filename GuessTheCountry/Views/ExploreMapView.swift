import SwiftUI

struct ExploreMapView: View {
    @StateObject private var store = CountryMapStore()
    @StateObject private var preferencesStore = UserPreferencesStore()
    @StateObject private var leaderboardStore = LeaderboardStore()
    @State private var viewport = MapViewportState()
    @State private var appMode: AppMode = .home
    @State private var selectedCountry: CountryFeature?
    @State private var quizSession: QuizSession?
    @State private var completedEntry: LeaderboardEntry?
    @State private var hasAppliedInitialViewport = false
    @State private var isShowingSettings = false
    @State private var audioService = GameSoundPlaybackService()
    @State private var isCoachmarkVisible = false

    var body: some View {
        ZStack {
            AppTheme.pageBackground
                .ignoresSafeArea()

            switch store.phase {
            case .loading:
                ProgressView("Ielādē pasaules karti...")
                    .progressViewStyle(.circular)
                    .tint(AppTheme.title)
                    .font(.headline)

            case .failed(let message):
                VStack(spacing: 14) {
                    Text("Karte nav pieejama")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.title)
                    Text(message)
                        .foregroundStyle(AppTheme.subtitle)
                    Button("Mēģināt vēlreiz") {
                        Task {
                            await store.load()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(24)

            case .ready(let collection):
                mapContent(for: collection)
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsSheet(
                preferencesStore: preferencesStore,
                onDone: { isShowingSettings = false }
            )
        }
    }

    @ViewBuilder
    private func mapContent(for collection: CountryCollection) -> some View {
        GeometryReader { proxy in
            let features = collection.features
            let mapRect = mapFrame(in: proxy.size, mapAspect: collection.mapAspect)
            let defaultViewport = defaultViewport(for: features, in: proxy.size, mapRect: mapRect)
            let selectedCode = selectedCountry?.id
            let quizFeedback = quizSession?.feedback ?? .idle
            let quizTargetCode = quizSession?.currentCountryCode
            let wrongCode = wrongCountryCode(from: quizFeedback)
            let hintedCode = hintedCountryCode(from: quizFeedback, targetCountryCode: quizTargetCode)
            let isShowingAdjustedView = abs(viewport.settledScale - defaultViewport.scale) > 0.01
                || abs(viewport.settledOffset.width - defaultViewport.offset.width) > 0.5
                || abs(viewport.settledOffset.height - defaultViewport.offset.height) > 0.5

            ZStack {
                CountryMapCanvas(
                    features: features,
                    mapAspect: collection.mapAspect,
                    viewport: $viewport,
                    selectedCountryCode: selectedCode,
                    targetCountryCode: quizTargetCode,
                    hintedCountryCode: hintedCode,
                    wrongCountryCode: wrongCode,
                    showCapitalDots: preferencesStore.preferences.capitalDotsEnabled,
                    interactionsEnabled: appMode != .home,
                    onCountryTap: { tappedCountry in
                        handleCountryTap(
                            tappedCountry,
                            features: features,
                            viewSize: proxy.size,
                            mapRect: mapRect
                        )
                    },
                    onBackgroundTap: {
                        handleBackgroundTap()
                    }
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    topOverlay(features: features)
                        .padding(.top, 14)
                        .padding(.horizontal, 18)

                    Spacer()

                    if isCoachmarkVisible {
                        coachmark
                            .padding(.horizontal, 18)
                            .padding(.bottom, 16)
                    }

                    if appMode == .results, let completedEntry {
                        resultsPanel(entry: completedEntry, features: features)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 28)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else if let selectedCountry {
                        CountryInfoCard(
                            country: selectedCountry,
                            context: cardContext,
                            onDismiss: dismissCard,
                            onPrimaryAction: primaryCardAction
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.horizontal, 18)
                        .padding(.bottom, 18)
                    } else if appMode == .home {
                        homePanel(features: features)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 28)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if appMode != .home && isShowingAdjustedView {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            resetButton(defaultViewport: defaultViewport)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, selectedCountry == nil ? 22 : 136)
                    }
                }
            }
            .onAppear {
                guard !hasAppliedInitialViewport else { return }
                viewport.commit(
                    clampedOffset: defaultViewport.offset,
                    clampedScale: defaultViewport.scale
                )
                hasAppliedInitialViewport = true
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: selectedCountry?.id)
        .animation(.spring(response: 0.32, dampingFraction: 0.9), value: appMode)
    }

    @ViewBuilder
    private func topOverlay(features: [CountryFeature]) -> some View {
        Group {
            switch appMode {
            case .home:
                HStack {
                    Spacer()
                    topCircleButton(systemName: "gearshape.fill", label: "Iestatījumi") {
                        isShowingSettings = true
                    }
                }

            case .explore:
                HStack(spacing: 10) {
                    modeChip(title: "Izpēte", systemImage: "globe.europe.africa.fill")
                    Spacer()
                    topCircleButton(systemName: "house.fill", label: "Sākums") {
                        goHome()
                    }
                    topCircleButton(systemName: "gearshape.fill", label: "Iestatījumi") {
                        isShowingSettings = true
                    }
                }

            case .quiz:
                if let targetCountry = quizTargetCountry(features: features), let quizSession {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Atrodi valsti")
                                    .font(.system(.caption, design: .rounded, weight: .bold))
                                    .foregroundStyle(AppTheme.muted)

                                Text(targetCountry.localizedName)
                                    .font(.system(size: 27, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.title)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.72)
                            }

                            Spacer(minLength: 0)

                            VStack(alignment: .trailing, spacing: 8) {
                                topCircleButton(systemName: "house.fill", label: "Sākums") {
                                    goHome()
                                }
                                topCircleButton(systemName: "gearshape.fill", label: "Iestatījumi") {
                                    isShowingSettings = true
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            Label(
                                "\(quizSession.completedCount + 1) / \(max(quizSession.totalCount, 1))",
                                systemImage: "target"
                            )
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(AppTheme.title)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(AppTheme.chip)
                            .clipShape(Capsule())

                            Text(quizFeedbackText(from: quizSession.feedback))
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(quizFeedbackColor(from: quizSession.feedback))
                                .lineLimit(2)

                            Spacer(minLength: 0)

                            Label("\(quizSession.score)", systemImage: "star.fill")
                                .font(.system(.subheadline, design: .rounded, weight: .bold))
                                .foregroundStyle(AppTheme.warning)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(AppTheme.chip)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(16)
                    .background(AppTheme.overlayBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(AppTheme.overlayStroke, lineWidth: 1)
                    )
                    .shadow(color: AppTheme.cardShadow, radius: 18, y: 8)
                } else {
                    HStack {
                        modeChip(title: "Viktorīna pabeigta", systemImage: "sparkles")
                        Spacer()
                        topCircleButton(systemName: "house.fill", label: "Sākums") {
                            goHome()
                        }
                        topCircleButton(systemName: "gearshape.fill", label: "Iestatījumi") {
                            isShowingSettings = true
                        }
                    }
                }

            case .results:
                HStack(spacing: 10) {
                    modeChip(title: "Rezultāts", systemImage: "rosette")
                    Spacer()
                    topCircleButton(systemName: "house.fill", label: "Sākums") {
                        goHome()
                    }
                }
            }
        }
    }

    private var coachmark: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Karti vari vilkt, pietuvināt un pieskarties valstīm.")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(AppTheme.title)

            Button("Sapratu") {
                isCoachmarkVisible = false
                preferencesStore.markCoachmarkSeen()
            }
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(AppTheme.primaryButtonText)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(AppTheme.primaryButton)
            .clipShape(Capsule())
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(AppTheme.overlayBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppTheme.overlayStroke, lineWidth: 1)
        )
    }

    private func homePanel(features: [CountryFeature]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Atklāj pasauli")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.title)

            Text("Meklē valstis uz kartes, mācies to nosaukumus un pārbaudi sevi viktorīnā.")
                .font(.system(.headline, design: .rounded, weight: .medium))
                .foregroundStyle(AppTheme.subtitle)

            VStack(spacing: 12) {
                actionButton(
                    title: "Atrodi valsti",
                    systemImage: "scope",
                    fill: AppTheme.primaryButton,
                    textColor: AppTheme.primaryButtonText
                ) {
                    startQuiz(features: features)
                }

                actionButton(
                    title: "Izpēti karti",
                    systemImage: "hand.draw.fill",
                    fill: AppTheme.secondaryButton,
                    textColor: AppTheme.title
                ) {
                    startExplore()
                }

                if let quizSession, !quizSession.isFinished {
                    actionButton(
                        title: "Turpināt",
                        systemImage: "arrow.clockwise.circle.fill",
                        fill: Color.white.opacity(0.10),
                        textColor: AppTheme.title
                    ) {
                        selectedCountry = nil
                        appMode = .quiz
                    }
                }
            }

            if !leaderboardStore.entries.isEmpty {
                leaderboardSection(entries: leaderboardStore.entries, highlightEntryID: completedEntry?.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(AppTheme.overlayBackground)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(AppTheme.overlayStrong, lineWidth: 1)
        )
        .shadow(color: AppTheme.cardShadow, radius: 20, y: 10)
    }

    private func actionButton(title: String, systemImage: String, fill: Color, textColor: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .bold))
                Text(title)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(textColor)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func modeChip(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(AppTheme.title)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(AppTheme.overlayBackground)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(AppTheme.overlayStroke, lineWidth: 1)
            )
    }

    private func topCircleButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AppTheme.title)
                .frame(width: 42, height: 42)
                .background(AppTheme.overlayBackground)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(AppTheme.overlayStroke, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func resetButton(defaultViewport: (scale: CGFloat, offset: CGSize)) -> some View {
        Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                viewport.commit(
                    clampedOffset: defaultViewport.offset,
                    clampedScale: defaultViewport.scale
                )
            }
        } label: {
            Image(systemName: "location.viewfinder")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(AppTheme.title)
                .frame(width: 48, height: 48)
                .background(AppTheme.overlayBackground)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .stroke(AppTheme.overlayStroke, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Atgriezt sākuma kartes skatu")
    }

    private var cardContext: CountryCardContext {
        if appMode == .quiz, let quizSession, case .success(_, let pointsAwarded, _) = quizSession.feedback {
            let actionTitle = quizSession.completedCount + 1 >= quizSession.totalCount ? "Pabeigt" : "Tālāk"
            return .quizSuccess(
                progressText: "\(quizSession.completedCount + 1) no \(quizSession.totalCount)",
                scoreText: "+\(pointsAwarded) punkti",
                actionTitle: actionTitle
            )
        }
        return .explore
    }

    private var primaryCardAction: (() -> Void)? {
        guard appMode == .quiz else { return nil }
        return {
            advanceQuiz()
        }
    }

    private func handleCountryTap(
        _ tappedCountry: CountryFeature?,
        features: [CountryFeature],
        viewSize: CGSize,
        mapRect: CGRect
    ) {
        guard let tappedCountry else { return }

        switch appMode {
        case .home:
            return

        case .explore:
            withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                selectedCountry = tappedCountry
            }

        case .quiz:
            guard var quizSession else { return }
            let feedback = quizSession.registerTap(countryCode: tappedCountry.id)
            self.quizSession = quizSession

            switch feedback {
            case .idle:
                break
            case .incorrect:
                withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                    selectedCountry = nil
                }
                if preferencesStore.preferences.audioEnabled {
                    audioService.playFailure()
                }
                if case .incorrect(_, let attempt, let revealHint) = feedback,
                   revealHint,
                   attempt == 5,
                   let targetCountry = quizTargetCountry(features: features) {
                    animateViewportFocus(on: targetCountry, in: viewSize, mapRect: mapRect)
                }
            case .success:
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    selectedCountry = tappedCountry
                }
                if preferencesStore.preferences.audioEnabled {
                    audioService.playSuccess()
                }
            case .completed:
                break
            }

        case .results:
            return
        }
    }

    private func handleBackgroundTap() {
        switch appMode {
        case .home:
            break
        case .explore:
            dismissCard()
        case .quiz:
            break
        case .results:
            break
        }
    }

    private func dismissCard() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            selectedCountry = nil
        }
    }

    private func startExplore() {
        appMode = .explore
        selectedCountry = nil
        completedEntry = nil
        if !preferencesStore.preferences.hasSeenCoachmark {
            isCoachmarkVisible = true
        }
    }

    private func startQuiz(features: [CountryFeature]) {
        selectedCountry = nil
        completedEntry = nil
        let session = QuizSession.make(
            scope: preferencesStore.preferences.defaultQuizScope,
            length: preferencesStore.preferences.defaultQuizLength,
            features: features
        )
        quizSession = session
        appMode = .quiz
        isCoachmarkVisible = false
    }

    private func advanceQuiz() {
        guard var quizSession else { return }
        quizSession.advanceAfterSuccess()
        self.quizSession = quizSession
        selectedCountry = nil
        if quizSession.isFinished {
            let entry = buildLeaderboardEntry(from: quizSession)
            completedEntry = entry
            _ = leaderboardStore.add(entry: entry)
            appMode = .results
        }
    }

    private func goHome() {
        audioService.stop()
        appMode = .home
        selectedCountry = nil
        isCoachmarkVisible = false
    }

    private func playAgain(features: [CountryFeature]) {
        startQuiz(features: features)
    }

    private func quizTargetCountry(features: [CountryFeature]) -> CountryFeature? {
        guard let code = quizSession?.currentCountryCode else { return nil }
        return features.first(where: { $0.id == code })
    }

    private func wrongCountryCode(from feedback: QuizAttemptFeedback) -> String? {
        guard case .incorrect(let countryCode, _, _) = feedback, !countryCode.isEmpty else {
            return nil
        }
        return countryCode
    }

    private func hintedCountryCode(from feedback: QuizAttemptFeedback, targetCountryCode: String?) -> String? {
        guard case .incorrect(_, _, let revealHint) = feedback, revealHint else { return nil }
        return targetCountryCode
    }

    private func quizFeedbackText(from feedback: QuizAttemptFeedback) -> String {
        switch feedback {
        case .idle:
            return "Pieskaries pareizajai valstij."
        case .incorrect(_, let attempt, let revealHint):
            if revealHint {
                return "Pārvietoju karti uz pareizo valsti. Pamēģini vēlreiz."
            }
            return attempt == 1 ? "Pamēģini vēlreiz." : "Turpini meklēt."
        case .success(_, let pointsAwarded, _):
            return "Lieliski, +\(pointsAwarded) punkti."
        case .completed:
            return "Viktorīna pabeigta."
        }
    }

    private func quizFeedbackColor(from feedback: QuizAttemptFeedback) -> Color {
        switch feedback {
        case .idle:
            return AppTheme.subtitle
        case .incorrect:
            return AppTheme.warning
        case .success, .completed:
            return AppTheme.success
        }
    }

    private func defaultViewport(
        for features: [CountryFeature],
        in size: CGSize,
        mapRect: CGRect
    ) -> (scale: CGFloat, offset: CGSize) {
        guard let poland = features.first(where: { $0.id == "PL" }) else {
            return MapViewportState.centeredViewport(
                around: CGPoint(x: 0.558, y: 0.246),
                scale: 7.4,
                in: size,
                mapRect: mapRect
            )
        }

        let focusPoint = poland.capitalPoint ?? CGPoint(
            x: poland.boundingBox.midX,
            y: poland.boundingBox.midY
        )

        return MapViewportState.centeredViewport(
            around: focusPoint,
            scale: 7.4,
            in: size,
            mapRect: mapRect
        )
    }

    private func mapFrame(in size: CGSize, mapAspect: CGFloat) -> CGRect {
        let padding: CGFloat = 18
        let insetBounds = CGRect(origin: .zero, size: size).insetBy(dx: padding, dy: padding)

        let width: CGFloat
        let height: CGFloat

        if insetBounds.width / insetBounds.height > mapAspect {
            height = insetBounds.height
            width = height * mapAspect
        } else {
            width = insetBounds.width
            height = width / mapAspect
        }

        return CGRect(
            x: insetBounds.midX - (width / 2),
            y: insetBounds.midY - (height / 2),
            width: width,
            height: height
        )
    }

    private func buildLeaderboardEntry(from session: QuizSession) -> LeaderboardEntry {
        let now = Date()
        return LeaderboardEntry(
            id: UUID(),
            title: "Luīze \(Self.resultDateFormatter.string(from: now))",
            score: session.score,
            stars: session.starRating,
            correctAnswers: session.completedCount,
            totalQuestions: session.totalCount,
            bestStreak: session.bestStreak,
            createdAt: now
        )
    }

    private func animateViewportFocus(on country: CountryFeature, in size: CGSize, mapRect: CGRect) {
        let targetViewport = MapViewportState.focusedViewport(
            for: country.boundingBox,
            in: size,
            mapRect: mapRect,
            anchorYRatio: 0.44
        )

        withAnimation(.interactiveSpring(response: 0.85, dampingFraction: 0.82, blendDuration: 0.2)) {
            viewport.commit(
                clampedOffset: targetViewport.offset,
                clampedScale: targetViewport.scale
            )
        }
    }

    private func resultsPanel(entry: LeaderboardEntry, features: [CountryFeature]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Spēle pabeigta")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.success)
                    Text(entry.title)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.title)
                }

                Spacer(minLength: 0)

                Text(String(repeating: "★", count: max(entry.stars, 1)))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.warning)
            }

            HStack(spacing: 12) {
                resultStat(title: "Punkti", value: "\(entry.score)")
                resultStat(title: "Pareizi", value: "\(entry.correctAnswers)/\(entry.totalQuestions)")
                resultStat(title: "Sērija", value: "\(entry.bestStreak)")
            }

            leaderboardSection(entries: leaderboardStore.entries, highlightEntryID: entry.id)

            HStack(spacing: 12) {
                actionButton(
                    title: "Vēl viena spēle",
                    systemImage: "arrow.clockwise.circle.fill",
                    fill: AppTheme.primaryButton,
                    textColor: AppTheme.primaryButtonText
                ) {
                    playAgain(features: features)
                }

                actionButton(
                    title: "Sākums",
                    systemImage: "house.fill",
                    fill: AppTheme.secondaryButton,
                    textColor: AppTheme.title
                ) {
                    goHome()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(AppTheme.overlayBackground)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(AppTheme.overlayStrong, lineWidth: 1)
        )
        .shadow(color: AppTheme.cardShadow, radius: 20, y: 10)
    }

    private func resultStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(AppTheme.muted)
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(AppTheme.title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.chip)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func leaderboardSection(entries: [LeaderboardEntry], highlightEntryID: UUID?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top 5 rezultāti")
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(AppTheme.title)

            ForEach(Array(entries.prefix(5).enumerated()), id: \.element.id) { index, entry in
                HStack(spacing: 12) {
                    Text("\(index + 1)")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.warning)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.title)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(AppTheme.title)
                            .lineLimit(1)
                        Text("★ \(entry.stars)  •  \(entry.correctAnswers)/\(entry.totalQuestions) pareizi")
                            .font(.system(.footnote, design: .rounded, weight: .semibold))
                            .foregroundStyle(AppTheme.subtitle)
                    }

                    Spacer(minLength: 0)

                    Text("\(entry.score)")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.title)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(highlightEntryID == entry.id ? AppTheme.chip.opacity(1.15) : Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private static let resultDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "lv_LV")
        formatter.dateFormat = "dd.MM HH:mm"
        return formatter
    }()
}

private struct SettingsSheet: View {
    @ObservedObject var preferencesStore: UserPreferencesStore
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Mācīšanās") {
                    Toggle("Atskaņot pareizi/nepareizi skaņas", isOn: Binding(
                        get: { preferencesStore.preferences.audioEnabled },
                        set: { preferencesStore.setAudioEnabled($0) }
                    ))

                    Toggle("Rādīt galvaspilsētu punktus", isOn: Binding(
                        get: { preferencesStore.preferences.capitalDotsEnabled },
                        set: { preferencesStore.setCapitalDotsEnabled($0) }
                    ))
                }

                Section("Viktorīna") {
                    Picker("Reģions", selection: Binding(
                        get: { preferencesStore.preferences.defaultQuizScope },
                        set: { preferencesStore.setDefaultQuizScope($0) }
                    )) {
                        ForEach(QuizScope.allCases) { scope in
                            Text(scope.title).tag(scope)
                        }
                    }

                    Picker("Garums", selection: Binding(
                        get: { preferencesStore.preferences.defaultQuizLength },
                        set: { preferencesStore.setDefaultQuizLength($0) }
                    )) {
                        ForEach(QuizSessionLength.allCases) { length in
                            Text(length.title).tag(length)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Iestatījumi")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Gatavs") {
                        onDone()
                    }
                }
            }
        }
    }
}
