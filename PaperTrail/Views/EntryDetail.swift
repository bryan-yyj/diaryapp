import SwiftUI
import SwiftData

struct EntryDetail: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    let entry: Entry
    @Query private var placements: [StickerPlacement]
    @Query private var tapePlacements: [TapePlacement]
    @State private var confirmDelete = false

    init(entry: Entry) {
        self.entry = entry
        let id = entry.id
        _placements = Query(filter: #Predicate<StickerPlacement> { $0.entryID == id })
        _tapePlacements = Query(filter: #Predicate<TapePlacement> { $0.entryID == id })
    }

    private var stickers: [PlacedSticker] { StickerPlacements.page(placements) }

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Button { dismiss() } label: {
                        Text("←")
                            .font(.hand(30))
                            .foregroundStyle(Ink.graphite)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back")

                    DiaryPage(
                        dateText: DiaryDate.text(entry.createdAt),
                        question: entry.question,
                        hasPhoto: entry.photoFileName != nil,
                        stickers: stickers,
                        tapes: TapePlacements.page(tapePlacements),
                        photo: {
                            if let photo = entry.photoFileName { PhotoImage(fileName: photo, thumb: false) }
                        },
                        note: {
                            Text(entry.note)
                                .font(.hand(21))
                                .foregroundStyle(Ink.graphite)
                        }
                    )

                    // Saved entries can't be edited (user decision). Deleting is still allowed.
                    HandButton(title: "Delete", color: Ink.tomato) { confirmDelete = true }
                        .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { delete() }
            Button("Keep it", role: .cancel) {}
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active && entry.isLocked { dismiss() }
        }
    }

    private func delete() {
        let photo = entry.photoFileName
        StickerPlacements.removeAll(entryID: entry.id, context: context)
        TapePlacements.removeAll(entryID: entry.id, context: context)
        context.delete(entry)
        do {
            try context.save()
            PhotoStore.delete(photo)   // only once the entry is really gone
        } catch {
            context.rollback()
        }
        dismiss()
    }
}
