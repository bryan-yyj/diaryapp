import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \Entry.createdAt) private var entries: [Entry]

    @AppStorage(Theme.storageKey) private var themeKey = Theme.paper.rawValue
    @State private var month = Date()
    /// Nothing is open until the writer taps a date.
    @State private var selected: Date?
    @State private var timelineOpen = true
    @State private var editorMode: EditorMode?
    @State private var showAddMenu = false
    @State private var showSettings = false
    @State private var showShop = false
    @AppStorage(Tour.seenKey) private var seenTour = false
    @State private var tourStep = 0
    /// The unfinished page, if there is one.
    @State private var draft = DraftStore.load()
    @State private var launched = false
    @State private var openEntry: Entry?
    @State private var confirmDiscard = false

    private var datesWithEntries: Set<String> { Set(entries.map(\.dayKey)) }

    private var dayEntries: [Entry] {
        guard let selected else { return [] }
        let key = DayKey.make(selected)
        return entries.filter { $0.dayKey == key }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
              ZStack(alignment: .bottom) {
                PaperBackground()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            CalendarGrid(
                                month: $month,
                                selected: $selected,
                                marked: datesWithEntries,
                                moods: Mood.byDay(entries),
                                weekOnly: selected != nil,
                                onPick: { _ in
                                    showAddMenu = false
                                    timelineOpen = true
                                    DispatchQueue.main.async {
                                        withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("top", anchor: .top) }
                                    }
                                }
                            )
                            .id("top")
                            .tourSpot(.calendar)
                            // With a day open, the month folds to its week and the day's timeline moves up.
                            if selected != nil { closeHandle }
                            if draft != nil { draftCard }
                            if let selected {
                                DayTimeline(
                                    entries: dayEntries,
                                    day: selected,
                                    isOpen: $timelineOpen,
                                    onOpen: open
                                )
                                .id("timeline")
                            } else {
                                hint
                                FlightDoodle()
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        // Room to scroll the last thing clear of the shop bubble.
                        .padding(.bottom, 80)
                    }
                    .overlay(alignment: .bottomTrailing) { shopBubble }
                    // The bar sits below the content instead of over it, so nothing is clouded.
                    .safeAreaInset(edge: .bottom, spacing: 0) { navBar }
                }

                if showAddMenu { addMenu }
              }
              .coachMarks(seenTour || showSettings ? [] : Tour.home, step: $tourStep) {
                  withAnimation { seenTour = true }
              }
              // Colors come from the theme, so rebuild when it changes (sheets stay open).
              .id(themeKey)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openEntry) { EntryDetail(entry: $0) }
            // Full screen: more room to write, and no accidental swipe away.
            .fullScreenCover(item: $editorMode, onDismiss: { draft = DraftStore.load() }) { mode in
                EntryEditor(startsWithCamera: mode == .photo)
            }
            .onAppear {
                guard !launched else { return }
                launched = true
                // Left the app mid-page: go straight back to it. A locked page waits to be asked.
                if seenTour, let draft, draft.wasOpen, !draft.isLocked { editorMode = .write }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showShop) { StickerShopView(onUse: { showShop = false }) }
            // The tour's hands-on steps: the writer opens the menu, then the diary.
            .onChange(of: showAddMenu) { _, open in if open { advanceTour(.openMenu) } }
            .onChange(of: editorMode) { _, mode in if mode != nil { advanceTour(.openDiary) } }
            // Replaying from Settings clears the flag; start again from the first step.
            .onChange(of: seenTour) { _, seen in if !seen { tourStep = 0 } }
        }
    }

    private func advanceTour(_ action: Tour.Action) {
        guard !seenTour else { return }
        let next = Tour.index(after: action, at: tourStep, in: Tour.home)
        // Never store a step past the end: the overlay may still redraw while it leaves.
        if next < Tour.home.count { tourStep = next } else { seenTour = true }
    }

    /// A pencil line under the week: tap it, or pull it down, to fold the timeline away
    /// and get the whole month back.
    private var closeHandle: some View {
        Button { closeDay() } label: {
            VStack(spacing: 4) {
                SketchLine(seed: 9)
                    .stroke(Ink.graphite.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 60, height: 4)
                Text("Show month")
                    .font(.hand(15, relativeTo: .footnote))
                    .foregroundStyle(Ink.pencil)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 12).onEnded { drag in
            if drag.translation.height > 30 { closeDay() }
        })
        .accessibilityLabel("Show the whole month")
        .accessibilityHint("Hides this day's timeline")
    }

    private func closeDay() {
        withAnimation(.easeOut(duration: 0.25)) { selected = nil }
    }

    /// The unfinished page: continue it or discard it. Shows none of what's on it.
    private var draftCard: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Unfinished page")
                    .font(.hand(19))
                    .foregroundStyle(Ink.graphite)
                if draft?.isLocked == true {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(Ink.graphite)
                        .accessibilityLabel("Locked")
                }
            }
            HStack {
                HandButton(title: "Discard", color: Ink.graphite) { askToDiscard() }
                    .accessibilityLabel("Discard your unfinished page")
                Spacer()
                HandButton(title: "Continue ›", color: Ink.tomato) { openEditor(.write) }
                    .accessibilityLabel("Continue your unfinished page")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .sketchBox(seed: 33, fill: Ink.marigold.opacity(0.25))
        .confirmationDialog("Throw this page away?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Throw away", role: .destructive) {
                DraftStore.clear()
                draft = nil
            }
            Button("Keep it", role: .cancel) {}
        }
    }

    /// A locked page needs Face ID to throw away, just as it does to open.
    private func askToDiscard() {
        guard DraftStore.load()?.isLocked == true else { confirmDiscard = true; return }
        Task {
            if await Auth.unlock(reason: "Discard your locked page") { confirmDiscard = true }
        }
    }

    /// Opens the editor, asking for Face ID first if the unfinished page is locked.
    private func openEditor(_ mode: EditorMode) {
        guard DraftStore.load()?.isLocked == true else { editorMode = mode; return }
        Task {
            if await Auth.unlock(reason: "Open your locked page") { editorMode = mode }
        }
    }

    private var hint: some View {
        HStack(spacing: 10) {
            Sparkle()
                .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .frame(width: 16, height: 16)
                .scaleEffect(x: -1)
            Text("Tap a date to open its diary")
                .font(.hand(19))
                .foregroundStyle(Ink.graphite)
            Sparkle()
                .stroke(Ink.lavenderDeep, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                .frame(width: 16, height: 16)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
    }

    /// A small way into the sticker shop, floating above the bar on the right.
    private var shopBubble: some View {
        Button {
            showAddMenu = false
            showShop = true
        } label: {
            VStack(spacing: 0) {
                Doodle(shape: ShoppingBagShape(), fill: Ink.blush).frame(width: 20, height: 22)
                Text("Shop")
                    .font(.hand(13, relativeTo: .caption))
                    .foregroundStyle(Ink.graphite)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(width: 56, height: 56)
            .background {
                ZStack {
                    Circle().fill(Ink.graphite.opacity(0.14)).offset(x: 2, y: 3)
                    Circle().fill(Ink.paperDeep)
                    SketchCircle(seed: 27, wobble: 0.7).stroke(Ink.graphite.opacity(0.75), lineWidth: 1.5)
                }
                .accessibilityHidden(true)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sticker shop")
        .padding(.trailing, 20)
        .padding(.bottom, 12)
    }

    // MARK: Bottom navbar

    private let navHeight: CGFloat = 66

    /// Calendar on the left, the add button in the middle, settings on the right.
    private var navBar: some View {
        HStack(alignment: .center, spacing: 0) {
            navIcon(label: "Calendar, jump to today", spot: .today, active: true) {
                CalendarDoodle().frame(width: 28, height: 26)
            } action: {
                showAddMenu = false
                timelineOpen = true
                withAnimation(.easeOut(duration: 0.25)) {
                    month = Date()
                    selected = Date()
                }
            }

            Button { toggleMenu() } label: {
                Text(showAddMenu ? "×" : "+")
                    .font(.title(32))
                    .foregroundStyle(Ink.graphite)
                    .frame(width: 52, height: 52)
                    .background {
                        ZStack {
                            Circle().fill(Ink.graphite.opacity(0.14)).offset(x: 2, y: 3)
                            Circle().fill(Ink.marigold.opacity(0.85))
                            SketchCircle(seed: 5, wobble: 0.6).stroke(Ink.graphite.opacity(0.75), lineWidth: 1.5)
                        }
                        .accessibilityHidden(true)
                    }
                    .tourSpot(.add)
                    .frame(maxWidth: .infinity, minHeight: navHeight - 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showAddMenu ? "Close menu" : "New entry")

            navIcon(label: "Settings", spot: .settings, active: false) {
                Doodle(shape: GearShape(), fill: nil).frame(width: 28, height: 28)
            } action: {
                showAddMenu = false
                showSettings = true
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .frame(height: navHeight)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                SketchLine(seed: 3)
                    .stroke(Ink.graphite.opacity(0.55), lineWidth: 1.4)
                    .frame(height: 3)
                Ink.paper
            }
            .ignoresSafeArea(edges: .bottom)
            .accessibilityHidden(true)
        }
    }

    private func navIcon<Icon: View>(
        label: String,
        spot: Tour.Spot? = nil,
        active: Bool,
        @ViewBuilder icon: () -> Icon,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            icon()
                .frame(width: 64, height: 46)
                .background {
                    if active {
                        Wash(seed: 8).fill(Ink.lavender.opacity(0.6)).accessibilityHidden(true)
                    }
                }
                .modifier(TourSpotIfAny(spot: spot))
                .frame(maxWidth: .infinity, minHeight: navHeight - 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Add menu

    /// Two choices that pop up above the add button.
    private var addMenu: some View {
        ZStack(alignment: .bottom) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { toggleMenu() }
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                menuChoice("Diary", seed: 41) {
                    Doodle(shape: PencilShape(), fill: Ink.marigold).frame(width: 26, height: 26)
                } action: { startEntry(.write) }
                .tourSpot(.diary)

                menuChoice("Take a photo", seed: 42) {
                    Doodle(shape: CameraShape(), fill: Ink.lavender).frame(width: 30, height: 26)
                } action: { startEntry(.photo) }
            }
            .padding(.bottom, navHeight + 14)
        }
        .transition(.opacity)
    }

    private func menuChoice<Icon: View>(
        _ title: String,
        seed: Int,
        @ViewBuilder icon: () -> Icon,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon()
                Text(title)
                    .font(.hand(20))
                    .foregroundStyle(Ink.graphite)
            }
            .padding(.horizontal, 22)
            .frame(minWidth: 190, minHeight: 54, alignment: .leading)
            .sketchBox(seed: seed, fill: Ink.paperDeep)
        }
        .buttonStyle(.plain)
    }

    private func toggleMenu() {
        withAnimation(.easeOut(duration: 0.15)) { showAddMenu.toggle() }
    }

    private func startEntry(_ mode: EditorMode) {
        showAddMenu = false
        openEditor(mode)
    }

    private func open(_ entry: Entry) {
        guard entry.isLocked else { openEntry = entry; return }
        Task {
            if await Auth.unlock(reason: "Open this locked entry") { openEntry = entry }
        }
    }
}

enum EditorMode: Identifiable {
    case write, photo
    var id: Self { self }
}

/// Soft color under a pencil outline: one hand-drawn icon.
private struct Doodle<S: Shape>: View {
    let shape: S
    let fill: Color?

    var body: some View {
        ZStack {
            if let fill { shape.fill(fill.opacity(0.45)) }
            shape.stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

private struct PencilShape: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y)
        }
        var path = Path()
        path.move(to: p(0.72, 0.02)); path.addLine(to: p(0.98, 0.28)); path.addLine(to: p(0.34, 0.92))
        path.addLine(to: p(0.04, 0.98)); path.addLine(to: p(0.10, 0.68)); path.closeSubpath()
        path.move(to: p(0.58, 0.16)); path.addLine(to: p(0.84, 0.42))
        path.move(to: p(0.10, 0.68)); path.addLine(to: p(0.34, 0.92))
        return path
    }
}

private struct CameraShape: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y)
        }
        var path = Path()
        path.move(to: p(0.03, 0.28)); path.addLine(to: p(0.30, 0.28)); path.addLine(to: p(0.38, 0.08))
        path.addLine(to: p(0.62, 0.08)); path.addLine(to: p(0.70, 0.28)); path.addLine(to: p(0.97, 0.28))
        path.addLine(to: p(0.97, 0.94)); path.addLine(to: p(0.03, 0.94)); path.closeSubpath()
        path.addEllipse(in: CGRect(x: r.minX + r.width * 0.31, y: r.minY + r.height * 0.40,
                                   width: r.width * 0.38, height: r.height * 0.38))
        return path
    }
}

private struct ShoppingBagShape: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y)
        }
        var path = Path()
        path.move(to: p(0.14, 0.32)); path.addLine(to: p(0.86, 0.32)); path.addLine(to: p(0.96, 0.96))
        path.addLine(to: p(0.04, 0.98)); path.closeSubpath()
        path.move(to: p(0.32, 0.46))
        path.addCurve(to: p(0.68, 0.46), control1: p(0.30, -0.08), control2: p(0.70, -0.08))
        return path
    }
}

private struct GearShape: Shape {
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY)
        let outer = min(r.width, r.height) / 2
        let inner = outer * 0.74
        func pt(_ angle: Double, _ radius: CGFloat) -> CGPoint {
            CGPoint(x: c.x + radius * CGFloat(cos(angle)), y: c.y + radius * CGFloat(sin(angle)))
        }
        var path = Path()
        let teeth = 8
        for i in 0..<teeth {
            let a = Double(i) / Double(teeth) * Double.pi * 2
            let pts = [pt(a - 0.2, inner), pt(a - 0.12, outer), pt(a + 0.12, outer), pt(a + 0.2, inner)]
            if i == 0 { path.move(to: pts[0]) } else { path.addLine(to: pts[0]) }
            for q in pts.dropFirst() { path.addLine(to: q) }
        }
        path.closeSubpath()
        path.addEllipse(in: CGRect(x: c.x - outer * 0.3, y: c.y - outer * 0.3, width: outer * 0.6, height: outer * 0.6))
        return path
    }
}

/// A tiny hand-drawn calendar page.
private struct CalendarDoodle: View {
    var body: some View {
        ZStack {
            SketchRect(seed: 21, wobble: 0.5).stroke(Ink.graphite, lineWidth: 1.6).padding(.top, 5)
            SketchLine(seed: 22).stroke(Ink.graphite, lineWidth: 1.6).frame(height: 2).offset(y: -2)
            SketchLine(seed: 23, vertical: true).stroke(Ink.graphite, lineWidth: 2).frame(width: 2, height: 7).offset(x: -6, y: -9)
            SketchLine(seed: 24, vertical: true).stroke(Ink.graphite, lineWidth: 2).frame(width: 2, height: 7).offset(x: 6, y: -9)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Calendar

private struct CalendarGrid: View {
    @Binding var month: Date
    @Binding var selected: Date?
    let marked: Set<String>
    /// The face for each day that has one. It takes the place of the number and dot.
    let moods: [String: Mood]
    /// Only the selected day's week, in one line.
    var weekOnly = false
    let onPick: (Date) -> Void

    private var cal: Calendar { .current }

    private var days: [Date?] {
        guard
            let start = cal.date(from: cal.dateComponents([.year, .month], from: month)),
            let range = cal.range(of: .day, in: .month, for: start)
        else { return [] }
        let lead = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        let dates: [Date?] = range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: start) }
        return Array(repeating: nil, count: lead) + dates
    }

    /// The seven days of the selected day's week, spilling into the next or last month if needed.
    private var week: [Date] {
        guard let selected, let start = cal.dateInterval(of: .weekOfYear, for: selected)?.start else { return [] }
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private var weekdays: [String] {
        let symbols = cal.veryShortWeekdaySymbols
        let shift = cal.firstWeekday - 1
        return Array(symbols[shift...] + symbols[..<shift])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            monthRow

            HStack(spacing: 0) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, d in
                    Text(d)
                        .font(.hand(17, relativeTo: .footnote))
                        .foregroundStyle(Ink.graphite)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
            .background {
                Wash(seed: 12).fill(Ink.lavender.opacity(0.6)).accessibilityHidden(true)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                if weekOnly {
                    ForEach(Array(week.enumerated()), id: \.element) { index, date in
                        dayCell(date, index: index)
                    }
                } else {
                    ForEach(Array(days.enumerated()), id: \.offset) { index, date in
                        if let date {
                            dayCell(date, index: index)
                        } else {
                            Color.clear.frame(height: 46)
                        }
                    }
                }
            }
        }
    }

    private var monthRow: some View {
        HStack(alignment: .bottom) {
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(month.formatted(.dateTime.month(.wide).year()))
                        .font(.title(28, relativeTo: .title))
                        .foregroundStyle(Ink.graphite)
                    Swoosh()
                        .stroke(Ink.marigold, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .frame(height: 9)
                        .accessibilityHidden(true)
                }
                .fixedSize()
                Sparkle()
                    .stroke(Ink.marigold, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 14, height: 14)
                    .offset(x: -16, y: -4)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 16)
            Spacer()
            HandButton(title: "‹") { shiftMonth(-1) }
                .accessibilityLabel(weekOnly ? "Previous week" : "Previous month")
            HandButton(title: "›") { shiftMonth(1) }
                .accessibilityLabel(weekOnly ? "Next week" : "Next month")
        }
    }

    private func dayCell(_ date: Date, index: Int) -> some View {
        let isSelected = selected.map { cal.isDate(date, inSameDayAs: $0) } ?? false
        let isToday = cal.isDateInToday(date)
        let hasEntries = marked.contains(DayKey.make(date))
        let mood = moods[DayKey.make(date)]
        return Button {
            withAnimation(.easeOut(duration: 0.25)) {
                selected = date
                month = date
            }
            onPick(date)
        } label: {
            VStack(spacing: 1) {
                Text("\(cal.component(.day, from: date))")
                    .font(.title(18, relativeTo: .body))
                    .foregroundStyle(Ink.graphite)
                SketchCircle(seed: index + 60, wobble: 0.5)
                    .fill(hasEntries ? Ink.graphite : Color.clear)
                    .frame(width: 5, height: 5)
            }
            // A day with a face shows only the face, over where the number was.
            .opacity(mood == nil ? 1 : 0)
            .frame(maxWidth: .infinity, minHeight: 46)
            .overlay {
                if let mood { MoodFace(mood: mood).padding(4) }
            }
            .background {
                ZStack {
                    if isToday && !isSelected {
                        SketchCircle(seed: index + 20, wobble: 2)
                            .fill(Ink.marigold.opacity(0.28))
                            .padding(5)
                    }
                    if isSelected {
                        SketchCircle(seed: index + 20, wobble: 1.1)
                            .stroke(Ink.lavenderDeep, lineWidth: 2)
                            .padding(3)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(mood.map { "has entries, mood \($0.name.lowercased())" } ?? (hasEntries ? "has entries" : ""))
    }

    /// Arrows step by week while one week shows, by month otherwise.
    private func shiftMonth(_ delta: Int) {
        if weekOnly, let selected, let next = cal.date(byAdding: .weekOfYear, value: delta, to: selected) {
            withAnimation(.easeOut(duration: 0.2)) {
                self.selected = next
                month = next
            }
            onPick(next)
            return
        }
        if let next = cal.date(byAdding: .month, value: delta, to: month) { month = next }
    }
}

// MARK: - Timeline

private struct DayTimeline: View {
    let entries: [Entry]
    let day: Date
    @Binding var isOpen: Bool
    let onOpen: (Entry) -> Void

    private var countText: String {
        switch entries.count {
        case 0: "No entries"
        case 1: "1 entry"
        default: "\(entries.count) entries"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { withAnimation(.easeOut(duration: 0.15)) { isOpen.toggle() } } label: {
                HStack {
                    Text(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                        .font(.title(20, relativeTo: .headline))
                        .foregroundStyle(Ink.graphite)
                    Spacer()
                    Text(countText)
                        .font(.hand(16, relativeTo: .footnote))
                        .foregroundStyle(Ink.graphite)
                    Chevron()
                        .stroke(Ink.graphite, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                        .frame(width: 14, height: 8)
                        .rotationEffect(.degrees(isOpen ? 0 : 180))
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background {
                    Wash(seed: 31).fill(Ink.lavender.opacity(0.6)).accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(day.formatted(date: .complete, time: .omitted)), \(countText)")
            .accessibilityHint(isOpen ? "Collapses the day" : "Opens the day")

            if isOpen {
                if entries.isEmpty {
                    Text("Nothing here yet.")
                        .font(.hand(20))
                        .foregroundStyle(Ink.pencil)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            TimelineRow(
                                entry: entry,
                                seed: index + 100,
                                isLast: index == entries.count - 1
                            ) { onOpen(entry) }
                        }
                    }
                }
            }
        }
    }
}

private struct TimelineRow: View {
    let entry: Entry
    let seed: Int
    let isLast: Bool
    let action: () -> Void

    @State private var expanded = false
    @State private var truncated = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // One pencil line down the left with a dot for each entry.
            ZStack(alignment: .top) {
                if !isLast {
                    SketchLine(seed: seed, vertical: true)
                        .stroke(Ink.graphite.opacity(0.75), lineWidth: 1.6)
                        .frame(width: 4)
                        .padding(.top, 16)
                }
                SketchCircle(seed: seed, wobble: 0.6)
                    .fill(Ink.graphite)
                    .frame(width: 10, height: 10)
                    .padding(.top, 11)
            }
            .frame(width: 12)
            .frame(maxHeight: .infinity, alignment: .top)
            .accessibilityHidden(true)

            // A note-only entry lines its first line up with the time, so a one-line note sits
            // level with it. A photo or a locked card still starts at the top.
            HStack(alignment: isNoteOnly ? .firstTextBaseline : .top, spacing: 8) {
            Text(entry.createdAt.formatted(date: .omitted, time: .shortened))
                .font(.hand(16, relativeTo: .footnote))
                .foregroundStyle(Ink.graphite)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background {
                    Wash(seed: seed + 5).fill(Ink.marigold.opacity(0.38)).accessibilityHidden(true)
                }
                .fixedSize()
                .padding(.top, 3)

            VStack(alignment: .leading, spacing: 0) {
                Button(action: action) { card }
                    .buttonStyle(.plain)
                if truncated && !entry.isLocked {
                    Button { withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() } } label: {
                        Text(expanded ? "Less" : "More")
                            .font(.hand(17))
                            .foregroundStyle(Ink.graphite)
                            .underline()
                            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(expanded ? "Show less of this entry" : "Show the whole entry")
                } else {
                    Spacer().frame(height: 18)
                }
            }
            }
        }
    }

    private var isNoteOnly: Bool { !entry.isLocked && entry.photoFileName == nil }

    @ViewBuilder
    private var card: some View {
        if entry.isLocked {
            HStack(spacing: 10) {
                Image(systemName: "lock")
                Text("Locked. Tap to open.")
                    .font(.hand(18))
            }
            .foregroundStyle(Ink.pencil)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sketchBox(seed: seed, fill: Ink.paperDeep)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if let photo = entry.photoFileName {
                    PhotoImage(fileName: photo)
                        .frame(height: 124)
                        .frame(maxWidth: .infinity)
                        .clipShape(SketchRect(seed: seed))
                        .overlay { SketchRect(seed: seed).stroke(Ink.graphite.opacity(0.85), lineWidth: 1.6) }
                }
                if !entry.note.isEmpty {
                    NoteText(text: entry.note, expanded: expanded, truncated: $truncated)
                }
            }
            // The whole row opens the entry, not just the letters of a short note.
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
            .contentShape(Rectangle())
        }
    }
}

/// A note that shows three lines, and tells its row when there is more to read.
private struct NoteText: View {
    let text: String
    let expanded: Bool
    @Binding var truncated: Bool
    @State private var shownHeight: CGFloat = 0
    @State private var fullHeight: CGFloat = 0

    var body: some View {
        Text(text)
            .font(.hand(17))
            .foregroundStyle(Ink.graphite)
            .lineLimit(expanded ? nil : 3)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(measure { shownHeight = $0; update() })
            .background {
                // The same text with no limit, only to learn how tall it would be.
                Text(text)
                    .font(.hand(17))
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .background(measure { fullHeight = $0; update() })
            }
    }

    private func measure(_ report: @escaping (CGFloat) -> Void) -> some View {
        GeometryReader { g in
            Color.clear
                .onAppear { report(g.size.height) }
                .onChange(of: g.size.height) { _, h in report(h) }
        }
    }

    private func update() {
        if !expanded { truncated = fullHeight > shownHeight + 1 }
    }
}

/// Marks a nav icon for the tour, when it has a spot.
private struct TourSpotIfAny: ViewModifier {
    let spot: Tour.Spot?
    func body(content: Content) -> some View {
        if let spot { content.tourSpot(spot) } else { content }
    }
}
