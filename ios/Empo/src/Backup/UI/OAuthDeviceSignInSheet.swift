// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import CoreImage.CIFilterBuiltins
import GameProbe
import SwiftUI

/// An empty screen that shows the sheet. A sheet takes its height and its
/// background from SwiftUI only when SwiftUI presents it.
struct OAuthDeviceSignInHost: View {

    let signIn: OAuthDeviceSignIn

    @State private var isOpen = true

    var body: some View {
        Color.clear.empoSheet(
            isPresented: $isOpen,
            onDismiss: { signIn.close(with: .cancelled) },
            content: { OAuthDeviceSignInSheet(signIn: signIn) })
    }
}

/// The QR code and the short code of a sign-in on another device.
private struct OAuthDeviceSignInSheet: View {

    let signIn: OAuthDeviceSignIn

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        StandardSheet(
            title: "Sign in to \(signIn.kind.serviceName)",
            barAction: SheetBarAction("Close") { signIn.close(with: .cancelled) }
        ) {
            if let code = signIn.code {
                let layout =
                    dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: Spacing.xl))
                    : AnyLayout(HStackLayout(spacing: Spacing.xl))
                layout {
                    QRCode(text: code.verificationURL.absoluteString)
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        SheetBodyText(
                            "On your phone, scan this or go to \(address(of: code)). Then enter this code:")
                        Text(verbatim: code.userCode)
                            .font(.title.monospaced().bold())
                            .lineLimit(1)
                            // A service can send up to 15 wide letters.
                            .minimumScaleFactor(0.4)
                            .textSelection(.enabled)
                            .speechSpellsOutCharacters()
                    }
                }
                SheetFootnote("Empo continues when you're done on your phone.")
            }
        } footer: {
            SheetQuietButton("Use the touchscreen instead") { signIn.close(with: .useThisDevice) }
                // The sheet opens on Close, because the page this opens
                // ignores the controller.
                .controllerFocusPriority(.last)
        }
    }

    /// Google allows no other change to the address.
    private func address(of code: OAuthDeviceCode) -> String {
        code.verificationURL.absoluteString.replacing(/^https?:\/\//, with: "")
    }
}

/// Black on white in both color schemes, because many scanners cannot
/// read a light code on a dark surface.
private struct QRCode: View {

    let text: String

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .padding(Spacing.md)
                .frame(width: 140, height: 140)
                .background(.white, in: .rect(cornerRadius: Radius.md))
        }
    }

    private var image: CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        return filter.outputImage.flatMap { CIContext().createCGImage($0, from: $0.extent) }
    }
}
