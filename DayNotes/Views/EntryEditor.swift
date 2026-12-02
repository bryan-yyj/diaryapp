import SwiftUI
import SwiftData
import PhotosUI

struct EntryEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// nil when writing a new entry.
    let entry: Entry?

    @State private var note = ""
    @State private var image: UIImage?
    @State private var photoChanged = false
    @State private var isLocked = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var bubblesVisible = false
    @State private var pinned: String?
    @State private var loaded = false
    @State private var alertMessage: String?
    @FocusState private var focused: Bool

    private var canSave: Bool {
        image != nil || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private let bubbleColors = [Ink.marigold.opacity(0.5), Ink.sage.opacity(0.55), Ink.blush.opacity(0.65)]

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(alignment: .leading, spacing: 0) {
                topBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        photoArea
                        if bubblesVisible { bubbles }
                        if let pinned { pinnedQuestion(pinned) }
                        noteField
                        if image == nil && !bubblesVisible && pinned == nil {
                            Button("need a prompt?") { bubblesVisible = true }
                                .font(.hand(17))
                                .foregroundStyle(Ink.pencil)
                                .underline()
                                .buttonStyle(.plain)
                                .frame(minHeight: 44)
                        }
                        lockRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 40)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .presentationBackground(Ink.paper)
        .task { await loadExisting() }
        .onChange(of: pickerItem) { _, item in Task { await loadPicked(item) } }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { picked in setPhoto(picked) }.ignoresSafeArea()
        }
        .alert("Day Notes", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("ok", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    // MARK: Pieces

    private var topBar: some View {
        HStack {
            HandButton(title: "cancel", color: Ink.pencil) { dismiss() }
            Spacer()
            HandButton(title: "save", color: canSave ? Ink.tomato : Ink.pencil.opacity(0.5)) { save() }
                .disabled(!canSave)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var photoArea: some View {
        if let image {
            VStack(alignment: .leading, spacing: 4) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .clipShape(SketchRect(seed: 9))
                    .overlay { SketchRect(seed: 9).stroke(Ink.graphite.opacity(0.85), lineWidth: 1.6) }
                HStack {
                    photoPickerLabel("change")
                    HandButton(title: "remove", color: Ink.pencil) {
                        self.image = nil
                        photoChanged = true
                        bubblesVisible = false
                    }
                }
            }
        } else {
            HStack(spacing: 14) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { showCamera = true } label: { addPhotoLabel("take a photo", seed: 11) }
                        .buttonStyle(.plain)
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    addPhotoLabel("choose a photo", seed: 12)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func addPhotoLabel(_ text: String, seed: Int) -> some View {
        Text(text)
            .font(.hand(18))
            .foregroundStyle(Ink.graphite)
            .padding(.horizontal, 16)
            .frame(minHeight: 64)
            .sketchBox(seed: seed, fill: Ink.paperDeep)
    }

    private func photoPickerLabel(_ text: String) -> some View {
        PhotosPicker(selection: $pickerItem, matching: .images) {
            Text(text)
                .font(.hand(19))
                .foregroundStyle(Ink.graphite)
                .padding(.horizontal, 6)
                .frame(minHeight: 44)
        }
    }

    private var bubbles: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(Prompts.all.enumerated()), id: \.offset) { index, question in
                HStack(spacing: 0) {
                    if index == 1 { Spacer(minLength: 36) }
                    Button { pin(question) } label: {
                        Text(question)
                            .font(.hand(17))
                            .foregroundStyle(Ink.graphite)
                            .multilineTextAlignment(.leading)
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 22)
                            .background {
                                ZStack {
                                    SketchBubble(seed: index + 30).fill(bubbleColors[index])
                                    SketchBubble(seed: index + 30).stroke(Ink.graphite.opacity(0.8), lineWidth: 1.5)
                                }
                                .accessibilityHidden(true)
                            }
                    }
                    .buttonStyle(.plain)
                    if index != 1 { Spacer(minLength: 36) }
                }
            }
        }
    }

    private func pinnedQuestion(_ text: String) -> some View {
        HStack(alignment: .top) {
            Text(text)
                .font(.hand(18))
                .foregroundStyle(Ink.graphite)
            Spacer()
            Button {
                pinned = nil
            } label: {
                Text("x").font(.hand(20)).foregroundStyle(Ink.pencil).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss question")
        }
        .padding(.leading, 16)
        .sketchBox(seed: 40, fill: Ink.marigold.opacity(0.35))
        .onTapGesture { bubblesVisible = true; pinned = nil }
    }

    private var noteField: some View {
        TextField("write something…", text: $note, axis: .vertical)
            .font(.hand(20))
            .foregroundStyle(Ink.graphite)
            .lineLimit(5...20)
            .focused($focused)
            .padding(16)
            .sketchBox(seed: 50, fill: Ink.paper)
    }

    private var lockRow: some View {
        Toggle(isOn: Binding(
            get: { isLocked },
            set: { wantsLock in
                if wantsLock && !Auth.isAvailable {
                    alertMessage = "Set a passcode on your phone first, then you can lock entries."
                } else {
                    isLocked = wantsLock
                }
            }
        )) {
            Text("lock this entry")
                .font(.hand(19))
                .foregroundStyle(Ink.graphite)
        }
        .tint(Ink.tomato)
        .frame(minHeight: 44)
    }

    // MARK: Actions

    private func pin(_ question: String) {
        pinned = question
        bubblesVisible = false
        focused = true
    }

    private func setPhoto(_ picked: UIImage) {
        image = picked
        photoChanged = true
        if pinned == nil { bubblesVisible = true }
    }

    private func loadPicked(_ item: PhotosPickerItem?) async {
        guard let item,
              let data = try? await item.loadTransferable(type: Data.self),
              let picked = UIImage(data: data)
        else { return }
        setPhoto(picked)
        pickerItem = nil
    }

    private func loadExisting() async {
        guard !loaded else { return }
        loaded = true
        guard let entry else { return }
        note = entry.note
        isLocked = entry.isLocked
        if let name = entry.photoFileName {
            image = await PhotoStore.load(name, thumb: false)
        }
    }

    private func save() {
        var newName: String?
        if photoChanged, let image {
            guard let name = PhotoStore.save(image) else {
                alertMessage = "Couldn't save that photo. Try again."
                return
            }
            newName = name
        }

        if let entry {
            entry.note = note
            entry.isLocked = isLocked
            if photoChanged {
                PhotoStore.delete(entry.photoFileName)
                entry.photoFileName = newName
            }
        } else {
            context.insert(Entry(note: note, photoFileName: newName, isLocked: isLocked))
        }
        try? context.save()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dismiss()
    }
}
