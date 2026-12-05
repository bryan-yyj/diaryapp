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
                        stickers: stickers,
                        tapes: TapePlacements.page(tapePlacements),
                        content: { pageContent(entry.page) }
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

    /// Text and pictures in the order they were written.
    @ViewBuilder
    private func pageContent(_ page: PageContent) -> some View {
        if !page.lead.isEmpty { writing(page.lead) }
        ForEach(page.blocks) { block in
            PagePhoto(scale: block.size) { PhotoImage(fileName: block.photo, thumb: false) }
            // An empty gap between two pictures keeps its line, so stickers stay where they were put.
            if !block.text.isEmpty {
                writing(block.text)
            } else if block.id != page.blocks.last?.id {
                writing(" ").accessibilityHidden(true)
            }
        }
    }

    private func writing(_ text: String) -> some View {
        Text(text)
            .font(.hand(21))
            .foregroundStyle(Ink.graphite)
            .lineSpacing(5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func delete() {
        let photos = entry.photoNames
        StickerPlacements.removeAll(entryID: entry.id, context: context)
        TapePlacements.removeAll(entryID: entry.id, context: context)
        context.delete(entry)
        do {
            try context.save()
            photos.forEach { PhotoStore.delete($0) }   // only once the entry is really gone
        } catch {
            context.rollback()
        }
        dismiss()
    }
}
