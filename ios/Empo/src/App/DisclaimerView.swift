// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import SwiftUI

/// First-launch disclaimer shown over the splash screen. The user must
/// acknowledge it before the library appears. It lives with the splash
/// logic in RootView.swift. `AppSettings.needsDisclaimer` drives it.
///
/// The view is pure presentation. It never reads or writes UserDefaults
/// directly. RootView runs the transition and calls
/// `AppSettings.shared.acknowledgeDisclaimer()` when the user taps through.
struct DisclaimerView: View {
    let onAcknowledge: () -> Void

    /// Drives the entry animation (scale + opacity). Starts false.
    /// onAppear flips it to true with a spring, which mirrors the
    /// splash logo's entrance.
    @State private var entered = false

    /// The GitHub line as an AttributedString, so the GitHub
    /// link can be both bold AND underlined. Markdown's `**bold**`
    /// alone is not visually distinct against the white-on-orange
    /// copy.
    private var githubReportLine: AttributedString {
        var attr = AttributedString(
            localized: "If one doesn't, tell me on [**GitHub**](\(GitInfo.issuesURL)).",
            comment:
                "First-launch welcome. \"One\" is a game that does not run. Keep the Markdown link. The placeholder is the URL of the issues page."
        )
        for run in attr.runs where run.link != nil {
            attr[run.range].underlineStyle = .single
        }
        return attr
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing._2xl) {
            Text("Welcome to Empo")
                .font(.largeTitle.weight(.bold))
                .fontDesign(.rounded)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("I build Empo alone in my spare time.")
                Text("Some games may not run yet.")
                // The build generates the URL from the git origin
                // (see project.yml's "Generate Git Info" phase).
                // The disclaimer thus always points at the fork
                // someone builds.
                Text(githubReportLine)
                    .tint(.white)
                    .controllerFocusLink(URL(string: GitInfo.issuesURL))
                    .controllerFocusRingColor(.white)
                Text("Enjoy!")
                    .padding(.top, Spacing.md)
                Text(verbatim: "Mateo.")
            }
            .font(.body.weight(.medium))
            .fontDesign(.rounded)
            .foregroundStyle(.white.opacity(0.9))
            .multilineTextAlignment(.leading)
            .lineSpacing(-4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)

            Button {
                Haptics.tap()
                onAcknowledge()
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(DisclaimerButtonStyle())
            .padding(.top, Spacing.lg)
        }
        .padding(.horizontal, Spacing._3xl)
        .scaleEffect(entered ? 1 : 0.97)
        .opacity(entered ? 1 : 0)
        .onAppear {
            withAnimation(Motion.gentle) {
                entered = true
            }
        }
    }
}

/// White capsule button for the orange splash background.
/// Contrasts the brand-colored backdrop with a white surface and
/// brand-colored text. Its focus ring is white, because a brand ring
/// does not show on the brand backdrop.
private struct DisclaimerButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControllerFocusButton(configuration: configuration, look: DisclaimerLook(), ring: .capsule)
            .controllerFocusRingColor(.white)
    }
}

private struct DisclaimerLook: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .fontDesign(.rounded)
            .foregroundStyle(Color.brand)
            .padding(.horizontal, Spacing._2xl)
            .padding(.vertical, Spacing.lg)
            .background(.white, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}
