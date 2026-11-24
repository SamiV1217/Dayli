import SwiftUI
import UIKit
import DayliCore
import DayliDesignSystem

/// First launch on a device (designs: Welcome, then iCloud on / iCloud off).
///
/// There are no Dayli accounts: the Apple Account is the identity, so the
/// second step only explains whether iCloud sync is on and what that means
/// for recovery.
struct WelcomeFlow: View {
    @Environment(CloudSyncMonitor.self) private var sync: CloudSyncMonitor?
    let onFinish: () -> Void

    @State private var showsICloudStep = false

    var body: some View {
        Group {
            if showsICloudStep {
                ICloudStep(sync: sync, onFinish: onFinish)
            } else {
                WelcomeStep { showsICloudStep = true }
            }
        }
        .animation(.easeInOut, value: showsICloudStep)
        .dayliBackground()
    }
}

private struct WelcomeStep: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                PageTitle("Dayli", size: 56)
                Text("Your bullet journal, drawn the way you like.")
                    .font(DayliFont.body(19, weight: .medium))
                    .foregroundStyle(DayliColor.mutedInk)
            }
            VStack(alignment: .leading, spacing: 20) {
                Feature(symbol: "pencil.tip", title: "Write and draw with Apple Pencil",
                        detail: "Every page is yours to ink.")
                Feature(symbol: "square.grid.3x3.fill", title: "Track habits, moods and money",
                        detail: "Colored grids that fill in as you go.")
                Feature(symbol: "calendar", title: "Your calendar, beside your pages",
                        detail: "Events show up where you plan.")
            }
            Spacer()
            VStack(spacing: 12) {
                Button("Get started", action: onContinue)
                    .buttonStyle(.dayliPrimary)
                    .frame(maxWidth: .infinity)
                // With iCloud there's nothing to sign in to: an existing
                // journal downloads by itself, so both paths lead to the same
                // iCloud check.
                Button("I already use Dayli", action: onContinue)
                    .buttonStyle(.dayliSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(28)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
    }
}

private struct ICloudStep: View {
    @Environment(\.openURL) private var openURL
    let sync: CloudSyncMonitor?
    let onFinish: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                PageTitle("Dayli", size: 56)
                Text("Your bullet journal, written by hand.")
                    .font(DayliFont.body(19, weight: .medium))
                    .foregroundStyle(DayliColor.mutedInk)
            }
            if let sync, !sync.hasCheckedAccount {
                ProgressView("Checking iCloud…")
                    .font(DayliFont.body())
                    .frame(maxWidth: .infinity)
            } else if sync?.isICloudAvailable ?? true {
                Feature(symbol: "icloud", title: "iCloud is on",
                        detail: "Your journal syncs privately between your iPhone and iPad.")
                Feature(symbol: "lock", title: "Only you can read it",
                        detail: "Entries and drawings are encrypted with keys kept in your iCloud Keychain. Dayli has no password to reset, and can't recover your journal if you lose access to that Keychain.")
                Spacer()
                Button("Continue", action: onFinish)
                    .buttonStyle(.dayliPrimary)
                    .frame(maxWidth: .infinity)
            } else {
                Feature(symbol: "icloud.slash", title: "iCloud is off",
                        detail: "Until you turn it on in Settings, your journal stays on this device only. It won't sync or back up, and can't be recovered if this device is lost.")
                Spacer()
                VStack(spacing: 12) {
                    // Opens Dayli's page in Settings; iCloud sign-in is at the
                    // top of the Settings app. The screen updates by itself
                    // when the person comes back signed in.
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.dayliPrimary)
                    .frame(maxWidth: .infinity)
                    Button("Continue on this device only", action: onFinish)
                        .buttonStyle(.dayliSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(28)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
    }
}

private struct Feature: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(DayliColor.teal)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(DayliFont.body(17, weight: .bold)).foregroundStyle(DayliColor.ink)
                Text(detail).font(DayliFont.body(16)).foregroundStyle(DayliColor.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
