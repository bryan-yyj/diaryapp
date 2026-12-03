import SwiftUI
import SwiftData
import PhotosUI

struct EntryEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var store

    /// "Take a photo" opens on the camera; "Diary" goes straight to the page.
    var startsWithCamera = true
    /// When this page was started. Shown on the page.
    @State private var startedAt = Date()

    @State private var note = ""
    @State private var image: UIImage?
    @State private var isLocked = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showGallery = false
    @State private var openGalleryAfterCamera = false
    @State private var pinned: String?
    @State private var loaded = false
    /// Set once any saved draft is back on the page; nothing is written to disk before that.
    @State private var ready = false
    @State private var showMore = false
    @State private var confirmDiscard = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var alertMessage: String?
    // Stickers: part of the draft, written to the entry when it is submitted.
    @State private var stickers: [PlacedSticker] = []
    // Washi tape: its own draft and drawing mode.
    @State private var tapes: [PlacedTape] = []
    @State private var tapeMode: String?
    @State private var decorating = false
    @State private var showShop = false
    // Submitting is final, so say so first (until "Don't show again" is ticked).
    @AppStorage(SubmitNotice.skipKey) private var skipNotice = false
    @State private var showNotice = false
    @State private var submitted = false
    @AppStorage(Tour.seenEditorKey) private var seenEditorTour = false
    @State private var editorTourStep = 0
    @State private var touring = false
    @State private var screenHeight: CGFloat = 800
    /// The sticker being pulled out of the collection, and where the finger is.
    @State private var pulled: (assetID: String, finger: CGPoint)?
    @State private var pageFrame: CGRect = .zero
    @State private var trayTop: CGFloat = .greatestFiniteMagnitude
    /// A sticker already on the page that is being held, and where the finger is (global).
    @State private var moving: (assetID: String, finger: CGPoint)?
    @State private var trayTopGlobal: CGFloat = .greatestFiniteMagnitude
    @State private var screenOrigin: CGPoint = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool

    // Floating prompt bubbles (new entries only).
    @State private var bubbles: [FloatingBubble] = []
    @State private var bubblesStarted = false
    @State private var skippedPrompts = false
    @State private var lastSpawn = Date()
    /// Where the bottom bar begins; bubbles float between the page and it.
    @State private var saveTop: CGFloat = 0
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// More bubbles drift in from the edges if nothing has been picked for this long.
    private let spawnEvery: TimeInterval = 10

    private var canSave: Bool {
        image != nil || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasLiveBubbles: Bool { bubbles.contains(where: \.isLive) }

    private var noteIsEmpty: Bool { note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// How many bubbles fit in the free area below the page (about one per 80pt of height).
    private var bubbleCapacity: Int {
        guard saveTop > 0, pageFrame.maxY > 0 else { return 3 }
        return max(2, min(6, Int((saveTop - pageFrame.maxY - 12) / 80)))
    }

    /// The writing space is roomy, and only shorter while bubbles need somewhere to float.
    private var noteLines: Int { focused || !hasLiveBubbles ? 12 : 4 }

    private var draft: EntryDraft {
        EntryDraft(note: note, isLocked: isLocked, pinned: pinned, stickers: stickers, tapes: tapes,
                   hasPhoto: image != nil, wasOpen: true)
    }

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(alignment: .leading, spacing: 0) {
                topBar
                ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Anything editor-only stays outside the page, so stickers land
                        // exactly where they'll show on the saved entry.
                        DiaryPage(
                            dateText: DiaryDate.text(startedAt),
                            question: pinned,
                            onDismissQuestion: { pinned = nil },
                            onTapQuestion: { switchQuestion() },
                            hasPhoto: image != nil,
                            stickers: stickers,
                            tapes: tapes,
                            decorating: decorating,
                            highlighted: isOverPage,
                            onMove: moveSticker,
                            onRemove: { id in stickers.removeAll { $0.id == id } },
                            onHold: { sticker, finger in moving = finger.map { (sticker.assetID, $0) } },
                            discards: { StickerPlacements.isOverBin(finger: $0, trayTop: trayTopGlobal) },
                            tapePlacing: tapeMode,
                            onAddTape: { tapes.append($0) },
                            photo: {
                                if let image {
                                    Image(uiImage: image).resizable().scaledToFill()
                                }
                            },
                            note: { noteField }
                        )
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("editor")) } action: { pageFrame = $0 }
                        .overlay(alignment: .topLeading) { if touring { tourPlaces } }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 20)
                }
                .scrollDismissesKeyboard(.interactively)
                // While placing tape, a drag on the page draws a strip instead of scrolling.
                .scrollDisabled(tapeMode != nil)
                .onChange(of: focused) { _, typing in
                    guard typing else { return }
                    // Bubbles make way, and the writing space comes to the top, above the keyboard.
                    BubbleField.retireAll(&bubbles)
                    showMore = false
                    guard note.count < 200 else { return }
                    Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        withAnimation { scroller.scrollTo("note", anchor: .top) }
                    }
                }
                }
                if decorating && tapeMode != nil {
                    TapeBar(placing: tapeMode, canUndo: !tapes.isEmpty, onUndo: undoTape,
                            onDone: { tapeMode = nil })
                        .transition(.opacity)
                } else if decorating {
                    StickerTray(available: screenHeight, onTap: tapSticker, onTape: pickTape,
                                onDrag: { pulled = ($0.id, $1) }, onDrop: releaseSticker,
                                onDragCancel: { pulled = nil },
                                onShop: { showShop = true }, onClose: { setDecorating(false) },
                                roomy: touring)
                        .overlay {
                            if pulled != nil || moving != nil { BinZone(armed: isOverBin) }
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("editor")).minY } action: { trayTop = $0 }
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { trayTopGlobal = $0 }
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
                bottomBar
            }

            // Bubbles hover in the free space below the note box; only the bubbles take taps.
            FloatingBubbleLayer(
                bubbles: bubbles,
                regionTop: pageFrame.maxY + 8,
                regionBottom: saveTop > 0 ? saveTop - 4 : .greatestFiniteMagnitude,
                onPop: pop
            )

            // The sticker following the finger, floating just above it.
            if let pulled {
                StickerArt(assetID: pulled.assetID)
                    .frame(width: 76, height: 76)
                    .position(x: pulled.finger.x, y: pulled.finger.y - StickerPlacements.dragLift)
                    .allowsHitTesting(false)
            }

            // A page sticker carried down to the bin (the page itself can't draw over the tray).
            if let moving, isOverBin {
                StickerArt(assetID: moving.assetID)
                    .frame(width: 64, height: 64)
                    .position(x: moving.finger.x - screenOrigin.x,
                              y: moving.finger.y - screenOrigin.y - StickerPlacements.dragLift)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomLeading) { moreMenu }
        .overlay {
            if showNotice {
                SubmitNoticeView(
                    onAcknowledge: { dontShowAgain in
                        if dontShowAgain { skipNotice = true }
                        showNotice = false
                        save()
                    },
                    onBack: { showNotice = false }
                )
                .transition(.opacity)
            }
        }
        .coachMarks(touring ? Tour.editor : [], step: $editorTourStep, onFinish: endTour)
        .onChange(of: decorating) { _, on in advanceTour(on ? .openDecorate : .closeDecorate) }
        .onChange(of: stickers.count) { old, new in advanceTour(new > old ? .addSticker : .moveSticker) }
        .onChange(of: tapes.count) { old, new in if new > old { advanceTour(.drawTape) } }
        .onChange(of: tapeMode) { _, mode in advanceTour(mode == nil ? .finishTape : .pickTape) }
        .coordinateSpace(name: "editor")
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { screenOrigin = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { screenHeight = $0 }
        .presentationBackground(Ink.paper)
        .task { await start() }
        // Autosave shortly after each change, and at once when the app is left.
        .task(id: draft) {
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled { keepDraft(open: true) }
        }
        .onChange(of: image) { _, photo in if ready { DraftStore.savePhoto(photo) } }
        .onChange(of: scenePhase) { _, phase in
            guard phase != .active else { return }
            keepDraft(open: true)
            // A locked page closes when the app leaves the foreground.
            if phase == .background && isLocked { close() }
        }
        .confirmationDialog("Throw this page away?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Throw away", role: .destructive) { discard() }
            Button("Keep it", role: .cancel) {}
        }
        .sheet(isPresented: $showShop) { StickerShopView(onUse: { showShop = false }) }
        .onChange(of: decorating) { _, on in
            if on { BubbleField.retireAll(&bubbles) }
        }
        .onChange(of: pickerItem) { _, item in Task { await loadPicked(item) } }
        .onChange(of: showGallery) { _, open in if !open { startBubbles() } }
        .onReceive(tick) { now in
            BubbleField.prune(&bubbles, now: now)
            // Once the writer starts typing, no new bubbles drift in.
            guard bubblesStarted, !skippedPrompts, !decorating, !showNotice, !touring, !focused, !showMore, pinned == nil, noteIsEmpty, !showCamera, !showGallery else {
                return
            }
            if now.timeIntervalSince(lastSpawn) >= spawnEvery {
                lastSpawn = now
                BubbleField.spawn(2, into: &bubbles, capacity: bubbleCapacity, now: now)
            }
        }
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
            if openGalleryAfterCamera {
                openGalleryAfterCamera = false
                showGallery = true
            } else {
                startBubbles()
            }
        }) {
            CameraPicker(
                onPick: { picked in
                    setPhoto(picked)
                    showCamera = false
                },
                onGallery: {
                    openGalleryAfterCamera = true
                    showCamera = false
                },
                onClose: { showCamera = false }
            )
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showGallery, selection: $pickerItem, matching: .images)
        .alert("Paper Trail", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage ?? "")
        }
    }

    // MARK: Pieces

    private var topBar: some View {
        HStack {
            Button { close() } label: {
                Text("←")
                    .font(.hand(30))
                    .foregroundStyle(Ink.graphite)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            .accessibilityHint("Your page is kept as a draft")
            Spacer()
            if isLocked {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Ink.graphite)
                    .accessibilityLabel("This entry will be locked")
            }
            if hasLiveBubbles {
                Button { skipPrompts() } label: {
                    Text("Skip")
                        .font(.hand(17))
                        .foregroundStyle(Ink.graphite)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background {
                            SketchRect(seed: 60, wobble: 1.6)
                                .stroke(Ink.graphite.opacity(0.8), lineWidth: 1.4)
                                .padding(.vertical, 6)
                                .accessibilityHidden(true)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip prompts")
            }
            if focused {
                HandButton(title: "Done") { focused = false }
                    .accessibilityHint("Hides the keyboard")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
    }

    /// Plain handwriting on the page, like the saved entry, with plenty of room to write.
    private var noteField: some View {
        TextField(
            "",
            text: $note,
            prompt: Text("Write a note…").foregroundStyle(Ink.pencil),
            axis: .vertical
        )
        .font(.hand(21))
        .foregroundStyle(Ink.graphite)
        .lineSpacing(5)
        .lineLimit(noteLines...)
        .focused($focused)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .id("note")
    }

    /// "+" for the photo and lock, Save in the middle, the wand on the right.
    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button {
                focused = false
                withAnimation(.easeOut(duration: 0.15)) { showMore.toggle() }
            } label: {
                Text(showMore ? "×" : "+")
                    .font(.title(28))
                    .foregroundStyle(Ink.graphite)
                    .frame(width: 46, height: 46)
                    .background {
                        ZStack {
                            SketchCircle(seed: 18, wobble: 0.7).fill(Ink.paperDeep)
                            SketchCircle(seed: 18, wobble: 0.7).stroke(Ink.graphite.opacity(0.75), lineWidth: 1.5)
                        }
                        .accessibilityHidden(true)
                    }
                    .tourSpot(.more)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showMore ? "Close options" : "Photo and lock")

            Button { submit() } label: {
                Text("Save entry")
                    .font(.title(21, relativeTo: .title3))
                    .foregroundStyle(Ink.graphite)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .sketchBox(seed: 70, fill: Ink.blush.opacity(canSave ? 0.9 : 0.4))
            }
            .tourSpot(.save)
            .buttonStyle(.plain)
            .disabled(!canSave)
            .opacity(canSave ? 1 : 0.6)

            WandButton(active: decorating) {
                showMore = false
                setDecorating(!decorating)
            }
            .tourSpot(.wand)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .named("editor")).minY
        } action: { saveTop = $0 }
    }

    @ViewBuilder
    private var moreMenu: some View {
        if showMore {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { showMore = false }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if CameraPicker.isUsable {
                        menuRow(image == nil ? "Take a photo" : "Retake photo") { showCamera = true }
                    }
                    menuRow("Choose a photo") { showGallery = true }
                    if image != nil {
                        menuRow("Remove photo", color: Ink.pencil) { image = nil }
                    }
                    SketchLine(seed: 19).stroke(Ink.graphite.opacity(0.35), lineWidth: 1).frame(height: 4)
                    Toggle(isOn: lockBinding) {
                        Text("Lock this entry")
                            .font(.hand(19))
                            .foregroundStyle(Ink.graphite)
                    }
                    .tint(Ink.tomato)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 6)
                    if !draft.isEmpty {
                        menuRow("Throw this page away", color: Ink.tomato) { confirmDiscard = true }
                    }
                }
                .padding(14)
                .frame(width: 270, alignment: .leading)
                .sketchBox(seed: 20, fill: Ink.paper)
                .padding(.leading, 16)
                .padding(.bottom, 72)
            }
            .transition(.opacity)
        }
    }

    private func menuRow(_ title: String, color: Color = Ink.graphite, action: @escaping () -> Void) -> some View {
        Button {
            showMore = false
            action()
        } label: {
            Text(title)
                .font(.hand(19))
                .foregroundStyle(color)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var lockBinding: Binding<Bool> {
        Binding(
            get: { isLocked },
            set: { wantsLock in
                if wantsLock && !Auth.isAvailable {
                    alertMessage = "Set a passcode on your phone first, then you can lock entries."
                } else {
                    isLocked = wantsLock
                }
            }
        )
    }

    // MARK: Prompt bubbles

    /// Bubbles begin once the camera and gallery are out of the way.
    private func startBubbles() {
        guard !bubblesStarted, !showCamera, !showGallery else { return }
        bubblesStarted = true
        // First new entry: show the editor tour once the page is up.
        if !seenEditorTour {
            Task {
                try? await Task.sleep(for: .milliseconds(700))
                withAnimation { touring = true }
            }
        }
        lastSpawn = Date()
        guard !skippedPrompts, !focused else { return }
        BubbleField.spawn(3, into: &bubbles, capacity: bubbleCapacity)
    }

    /// Pop the tapped bubble: it becomes the guiding question and the rest drift away.
    private func pop(_ bubble: FloatingBubble) {
        let now = Date()
        for i in bubbles.indices {
            if bubbles[i].id == bubble.id {
                bubbles[i].poppedAt = now
            } else if bubbles[i].isLive {
                bubbles[i].leavingSince = now
            }
        }
        pinned = bubble.text
        focused = true
    }

    private func skipPrompts() {
        skippedPrompts = true
        BubbleField.retireAll(&bubbles)
    }

    /// Tapping the pinned question sends in a fresh set to choose from.
    private func switchQuestion() {
        // No new bubbles while decorating: they would float over the sticker collection.
        guard !decorating else { return }
        let old = pinned
        focused = false
        pinned = nil
        skippedPrompts = false
        lastSpawn = Date()
        BubbleField.spawn(3, into: &bubbles, capacity: bubbleCapacity)
        if let old { bubbles.removeAll { $0.text == old && $0.isLive } }
    }

    // MARK: Tour

    /// Unseen markers on the page that the tour lights up. Overlaid, so nothing on the page moves.
    private var tourPlaces: some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
                .frame(width: 130, height: 90)
                .tourSpot(.dropZone)
                .padding(.top, 104)
                .padding(.trailing, 12)
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 96)
                .tourSpot(.trace)
                .padding(.top, 220)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func advanceTour(_ action: Tour.Action) {
        guard touring else { return }
        let next = Tour.index(after: action, at: editorTourStep, in: Tour.editor)
        if next < Tour.editor.count { editorTourStep = next } else { endTour() }
    }

    private func endTour() {
        withAnimation { touring = false }
        seenEditorTour = true
    }

    // MARK: Tape

    private func pickTape(_ tape: TapeDesign) {
        guard TapePlacements.canUse(tape.id, owned: store.owned) else { showShop = true; return }
        tapeMode = tape.id
    }

    /// Takes off the strip drawn last. Works on a restored draft too.
    private func undoTape() {
        _ = tapes.popLast()
    }

    /// Pulls the sticker collection up, or puts it away.
    private func setDecorating(_ on: Bool) {
        if !on { tapeMode = nil }
        if on { focused = false }
        withAnimation(.easeOut(duration: 0.25)) { decorating = on }
    }

    private func dropSticker(_ assetID: String, x: Double, y: Double) {
        guard StickerPlacements.canUse(assetID, owned: store.owned) else { showShop = true; return }
        let p = StickerPlacements.clamp(x: x, y: y)
        stickers.append(PlacedSticker(assetID: assetID, x: p.x, y: p.y))
    }

    private func moveSticker(_ id: UUID, x: Double, y: Double) {
        guard let i = stickers.firstIndex(where: { $0.id == id }) else { return }
        stickers[i].x = x
        stickers[i].y = y
        advanceTour(.moveSticker)
    }

    private var isOverPage: Bool {
        guard let pulled else { return false }
        return StickerPlacements.dropPosition(finger: pulled.finger, page: pageFrame, trayTop: trayTop) != nil
    }

    private var isOverBin: Bool {
        if let pulled {
            return StickerPlacements.isOverBin(finger: pulled.finger, trayTop: trayTop, lift: StickerPlacements.dragLift)
        }
        if let moving { return StickerPlacements.isOverBin(finger: moving.finger, trayTop: trayTopGlobal) }
        return false
    }

    private func releaseSticker(_ sticker: Sticker, at finger: CGPoint) {
        pulled = nil
        guard let spot = StickerPlacements.dropPosition(finger: finger, page: pageFrame, trayTop: trayTop) else { return }
        dropSticker(sticker.id, x: spot.x, y: spot.y)
    }

    private func tapSticker(_ sticker: Sticker) {
        let spot = StickerPlacements.defaultSpot(count: stickers.count)
        dropSticker(sticker.id, x: spot.x, y: spot.y)
    }

    // MARK: Actions

    private func setPhoto(_ picked: UIImage) {
        image = picked
    }

    private func loadPicked(_ item: PhotosPickerItem?) async {
        guard let item,
              let data = try? await item.loadTransferable(type: Data.self),
              let picked = UIImage(data: data)
        else { return }
        setPhoto(picked)
        pickerItem = nil
    }

    private func start() async {
        guard !loaded else { return }
        loaded = true
        restoreDraft()
        ready = true
        // Camera first. No camera, or turned off: straight to the page.
        if startsWithCamera && CameraPicker.isUsable { showCamera = true } else { startBubbles() }
    }

    // MARK: Draft

    private func restoreDraft() {
        guard let saved = DraftStore.load() else { return }
        note = saved.note
        isLocked = saved.isLocked
        pinned = saved.pinned
        stickers = saved.stickers
        tapes = saved.tapes
        if saved.hasPhoto { image = DraftStore.loadPhoto() }
        // Someone already writing doesn't need new questions.
        if !noteIsEmpty || pinned != nil { skippedPrompts = true }
    }

    private func keepDraft(open: Bool) {
        guard ready, !submitted else { return }
        var current = draft
        current.wasOpen = open
        DraftStore.save(current)
    }

    /// Leaving the page keeps what's on it.
    private func close() {
        keepDraft(open: false)
        submitted = true      // nothing else may write over it while the page closes
        dismiss()
    }

    private func discard() {
        submitted = true
        DraftStore.clear()
        dismiss()
    }

    private func submit() {
        guard canSave else { return }
        focused = false
        if SubmitNotice.shouldShow(skipped: skipNotice) {
            withAnimation(.easeOut(duration: 0.15)) { showNotice = true }
        } else {
            save()
        }
    }

    private func save() {
        guard canSave, !submitted else { return }
        var photoName: String?
        if let image {
            guard let name = PhotoStore.save(image) else {
                alertMessage = "Couldn't save that photo. Try again."
                return
            }
            photoName = name
        }
        submitted = true
        let entry = Entry(note: note, photoFileName: photoName, isLocked: isLocked, question: pinned)
        context.insert(entry)
        StickerPlacements.save(stickers, for: entry, owned: store.owned, context: context)
        TapePlacements.save(tapes, for: entry, owned: store.owned, context: context)
        do {
            try context.save()
        } catch {
            // Keep the draft: it is now the only copy of the page.
            context.rollback()
            PhotoStore.delete(photoName)
            submitted = false
            alertMessage = "Couldn't save your entry. Try again."
            return
        }
        DraftStore.clear()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dismiss()
    }
}
