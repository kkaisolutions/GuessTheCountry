import SwiftUI

enum CountryCardContext: Equatable {
    case explore
    case quizSuccess(progressText: String, scoreText: String, actionTitle: String)
}

struct CountryInfoCard: View {
    let country: CountryFeature
    let context: CountryCardContext
    let onDismiss: () -> Void
    let onPrimaryAction: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                FlagImage(assetPath: country.flagAssetPath, countryName: country.localizedName)

                VStack(alignment: .leading, spacing: 8) {
                    Text(eyebrowText)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(eyebrowColor)

                    Text(country.localizedName)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.bottomCardText)
                        .minimumScaleFactor(0.72)
                        .lineLimit(2)

                    if !country.capitalName.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(AppTheme.bottomCardMuted)
                            Text(country.capitalName)
                                .font(.system(.headline, design: .rounded, weight: .semibold))
                                .foregroundStyle(AppTheme.bottomCardMuted)
                        }
                        .accessibilityLabel("Galvaspilsēta: \(country.capitalName)")
                    }
                }

                Spacer(minLength: 0)

                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.bottomCardMuted)
                        .frame(width: 32, height: 32)
                        .background(Color.black.opacity(0.05))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aizvērt kartīti")
            }

            if case .quizSuccess(let progressText, let scoreText, let actionTitle) = context {
                HStack(spacing: 12) {
                    Label(progressText, systemImage: "sparkles")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(AppTheme.success)

                    Text(scoreText)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.bottomCardText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppTheme.primaryButton.opacity(0.82))
                        .clipShape(Capsule())

                    Spacer(minLength: 0)

                    if let onPrimaryAction {
                        Button(actionTitle) {
                            onPrimaryAction()
                        }
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(AppTheme.primaryButtonText)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(AppTheme.primaryButton)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Text("Pieskaries ārpus kartītes vai krustiņam, lai turpinātu.")
                    .font(.system(.footnote, design: .rounded, weight: .medium))
                    .foregroundStyle(AppTheme.bottomCardMuted.opacity(0.92))
            }
        }
        .padding(22)
        .background(AppTheme.bottomCard)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.white.opacity(0.78), lineWidth: 1.2)
        )
        .shadow(color: AppTheme.cardShadow, radius: 24, y: 12)
        .accessibilityElement(children: .combine)
    }

    private var eyebrowText: String {
        switch context {
        case .explore:
            return "Valsts"
        case .quizSuccess:
            return "Pareizi"
        }
    }

    private var eyebrowColor: Color {
        switch context {
        case .explore:
            return AppTheme.bottomCardMuted
        case .quizSuccess:
            return AppTheme.success
        }
    }
}

private struct FlagImage: View {
    let assetPath: String
    let countryName: String

    var body: some View {
        Group {
            if let image = loadImage() {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.gray.opacity(0.12))
                    .overlay(
                        Image(systemName: "flag.fill")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppTheme.bottomCardMuted.opacity(0.65))
                    )
            }
        }
        .frame(width: 94, height: 68)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 1)
        )
        .accessibilityLabel("Karogs: \(countryName)")
    }

    private func loadImage() -> UIImage? {
        guard !assetPath.isEmpty, let resourceURL = Bundle.main.resourceURL else {
            return nil
        }
        let url = resourceURL.appendingPathComponent(assetPath)
        return UIImage(contentsOfFile: url.path)
    }
}
