import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PhotoStore.backupKey) private var backupEnabled = false
    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue
    @Environment(StoreManager.self) private var store
    @State private var showThemes = false
    @State private var showCredits = false
    @AppStorage(Tour.seenKey) private var seenTour = true
    @AppStorage(Tour.seenEditorKey) private var seenEditorTour = true

    private var theme: Theme { Theme(rawValue: themeKey) ?? .paper }

    var body: some View {
        content
            // Colors come from the theme, so rebuild when it changes (the theme sheet stays open).
            .id(themeKey)
            .sheet(isPresented: $showThemes) { ThemeView() }
            .sheet(isPresented: $showCredits) { CreditsView() }
            .presentationBackground(Ink.paper)
            .onDisappear { store.clearNotice() }
    }

    private var content: some View {
        ZStack {
            PaperBackground()
            ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Settings")
                            .font(.title(32, relativeTo: .title))
                            .foregroundStyle(Ink.graphite)
                        Swoosh()
                            .stroke(Ink.lavenderDeep.opacity(0.75), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .frame(width: 120, height: 10)
                            .accessibilityHidden(true)
                    }
                    Spacer()
                    HandButton(title: "Done", color: Ink.tomato) { dismiss() }
                }

                Button { showThemes = true } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Theme")
                                .font(.hand(21))
                                .foregroundStyle(Ink.graphite)
                            Text(theme.name)
                                .font(.hand(17))
                                .foregroundStyle(Ink.pencil)
                        }
                        Spacer()
                        HStack(spacing: -6) {
                            ForEach(Array([Ink.lavender, Ink.marigold, Ink.sage].enumerated()), id: \.offset) { i, color in
                                ZStack {
                                    SketchCircle(seed: 70 + i, wobble: 0.5).fill(color)
                                    SketchCircle(seed: 70 + i, wobble: 0.5).stroke(Ink.graphite.opacity(0.7), lineWidth: 1.2)
                                }
                                .frame(width: 24, height: 24)
                            }
                        }
                        .accessibilityHidden(true)
                        Text("›")
                            .font(.hand(26))
                            .foregroundStyle(Ink.graphite)
                    }
                    .padding(16)
                    .frame(minHeight: 44)
                    .sketchBox(seed: 82, fill: Ink.paperDeep)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Theme, \(theme.name)")
                .accessibilityHint("Opens the color themes")

                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $backupEnabled) {
                        Text("Back up my diary")
                            .font(.hand(21))
                            .foregroundStyle(Ink.graphite)
                    }
                    .tint(Ink.tomato)
                    .frame(minHeight: 44)
                    .onChange(of: backupEnabled) { _, _ in PhotoStore.applyBackupPreference() }

                    Text(backupEnabled
                         ? "Your diary is included in your phone's backups."
                         : "Off. If you lose this phone or delete the app, your entries are gone for good.")
                        .font(.hand(17))
                        .foregroundStyle(Ink.pencil)
                }
                .padding(16)
                .sketchBox(seed: 80, fill: Ink.paperDeep)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Who can see this?")
                        .font(.hand(21))
                        .foregroundStyle(Ink.graphite)
                    Text("Only whoever holds this phone. No account, nothing uploaded. Lock an entry before you save it to keep it behind Face ID or your passcode.")
                        .font(.hand(17))
                        .foregroundStyle(Ink.pencil)
                }

                // Quieter group (user decision): lighter wording, no explanations.
                VStack(alignment: .leading, spacing: 2) {
                    Text("About")
                        .font(.hand(21))
                        .foregroundStyle(Ink.graphite.opacity(0.65))
                    HandButton(title: "How it works", color: Ink.graphite.opacity(0.65)) {
                        // The tour runs over the real screens, so close Settings first.
                        seenTour = false
                        seenEditorTour = false
                        dismiss()
                    }
                    HandButton(title: store.isRestoring ? "Restoring…" : "Restore purchases",
                               color: Ink.graphite.opacity(0.65)) {
                        Task { await store.restore() }
                    }
                    .disabled(store.isRestoring)
                    HandButton(title: "Artwork & licenses", color: Ink.graphite.opacity(0.65)) { showCredits = true }
                    if let notice = store.notice {
                        Text(notice)
                            .font(.hand(17))
                            .foregroundStyle(Ink.graphite)
                    }
                }
            }
            .padding(20)
            }
        }
    }
}
