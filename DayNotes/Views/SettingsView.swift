import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PhotoStore.backupKey) private var backupEnabled = false

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    Text("settings")
                        .font(.title(30, relativeTo: .title))
                        .foregroundStyle(Ink.graphite)
                    Spacer()
                    HandButton(title: "done", color: Ink.tomato) { dismiss() }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $backupEnabled) {
                        Text("back up my diary")
                            .font(.hand(21))
                            .foregroundStyle(Ink.graphite)
                    }
                    .tint(Ink.tomato)
                    .frame(minHeight: 44)
                    .onChange(of: backupEnabled) { _, _ in PhotoStore.applyBackupPreference() }

                    Text(backupEnabled
                         ? "your diary is included in your phone's backups."
                         : "off. if you lose this phone or delete the app, your entries are gone for good.")
                        .font(.hand(17))
                        .foregroundStyle(Ink.pencil)
                }
                .padding(16)
                .sketchBox(seed: 80, fill: Ink.paperDeep)

                VStack(alignment: .leading, spacing: 8) {
                    Text("who can see this?")
                        .font(.hand(21))
                        .foregroundStyle(Ink.graphite)
                    Text("only whoever holds this phone. no account, nothing uploaded. lock any entry to keep it behind face id or your passcode.")
                        .font(.hand(17))
                        .foregroundStyle(Ink.pencil)
                }

                Spacer()
            }
            .padding(20)
        }
        .presentationBackground(Ink.paper)
    }
}
