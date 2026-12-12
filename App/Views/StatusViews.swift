import SwiftUI

extension ServiceController.State {
    var color: Color {
        switch self {
        case .running: .green
        case .partiallyRunning, .helperUnavailable: .orange
        case .someStopped: .yellow
        case .failed: .red
        case .working, .unknown: .blue
        case .stopped, .notInstalled: .gray
        }
    }
}

struct StatusDot: View {
    let state: ServiceController.State

    var body: some View {
        Circle()
            .fill(state.color)
            .frame(width: 8, height: 8)
            .accessibilityLabel(state.title)
    }
}

struct StatusBadge: View {
    let state: ServiceController.State

    var body: some View {
        HStack(spacing: 6) {
            if state == .working {
                ProgressView().controlSize(.small)
            } else {
                StatusDot(state: state)
            }
            Text(state.title)
                .foregroundStyle(.secondary)
        }
    }
}

/// An edition that runs as the user has no helper to wait for.
struct HelperBanner: View {
    @Binding var selection: SidebarItem?
    var body: some View { EmptyView() }
}

/// "Waiting for the previous helper to quit… 23 s", updated every second.
struct HelperReplacementCountdown: View {
    let deadline: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let seconds = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
            Text(seconds > 0 ? "Updating the helper… \(seconds) s" : "Connecting to the updated helper…")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

/// On the Overview when a newer version of MacServ is out.
struct AppUpdateBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let updates = model.appUpdates
        if let release = updates.available, let version = release.version {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle").foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacServ \(version.description) is available").bold()
                    if updates.installedWithHomebrew {
                        Text("Homebrew installed MacServ, so update it in Terminal: \(AppUpdates.homebrewCommand)")
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    } else {
                        Text("You have \(updates.current?.description ?? "an older version"). Download the new one and drag it to Applications, replacing this one.")
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button("What's New…") { updates.openReleasePage() }
            }
            .padding(10)
            .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

/// MacServ › Check for Updates…: checks now and says what it found.
struct CheckForUpdatesButton: View {
    let updates: AppUpdates

    var body: some View {
        Button("Check for Updates…") {
            Task {
                await updates.check()
                let alert = NSAlert()
                if let message = updates.lastError {
                    alert.messageText = "Couldn't check for updates"
                    alert.informativeText = message
                } else if let release = updates.available, let version = release.version {
                    alert.messageText = "MacServ \(version.description) is available"
                    alert.informativeText = updates.installedWithHomebrew
                        ? "Homebrew installed MacServ, so update it in Terminal:\n\n\(AppUpdates.homebrewCommand)"
                        : "You have \(updates.current?.description ?? "an older version"). Download the new version and drag it to Applications, replacing this one. Your websites, settings and data stay as they are."
                    alert.addButton(withTitle: "What's New…")
                    alert.addButton(withTitle: "Later")
                } else {
                    alert.messageText = "MacServ is up to date"
                    alert.informativeText = "\(updates.current?.description ?? "This version") is the newest version."
                }
                NSApp.activate()
                if alert.runModal() == .alertFirstButtonReturn, updates.available != nil, updates.lastError == nil {
                    updates.openReleasePage()
                }
            }
        }
        .disabled(updates.isChecking)
    }
}
