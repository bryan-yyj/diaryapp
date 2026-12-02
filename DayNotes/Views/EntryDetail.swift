import SwiftUI
import SwiftData

struct EntryDetail: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    let entry: Entry
    @State private var showEditor = false
    @State private var confirmDelete = false

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HandButton(title: "← back", color: Ink.pencil) { dismiss() }

                    Text(entry.createdAt.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute()).lowercased())
                        .font(.hand(18, relativeTo: .headline))
                        .foregroundStyle(Ink.pencil)

                    if let photo = entry.photoFileName {
                        PhotoImage(fileName: photo, thumb: false)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 260, maxHeight: 420)
                            .clipShape(SketchRect(seed: 70))
                            .overlay { SketchRect(seed: 70).stroke(Ink.graphite.opacity(0.85), lineWidth: 1.6) }
                    }

                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.hand(21))
                            .foregroundStyle(Ink.graphite)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    HStack(spacing: 20) {
                        HandButton(title: "edit") { showEditor = true }
                        HandButton(title: "delete", color: Ink.tomato) { confirmDelete = true }
                    }
                    .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showEditor) { EntryEditor(entry: entry) }
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { delete() }
            Button("Keep it", role: .cancel) {}
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && entry.isLocked && !showEditor { dismiss() }
        }
    }

    private func delete() {
        PhotoStore.delete(entry.photoFileName)
        context.delete(entry)
        try? context.save()
        dismiss()
    }
}
