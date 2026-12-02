import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \Entry.createdAt) private var entries: [Entry]

    @State private var month = Date()
    @State private var selected = Date()
    @State private var showEditor = false
    @State private var showSettings = false
    @State private var openEntry: Entry?

    private var datesWithEntries: Set<String> { Set(entries.map(\.dayKey)) }

    private var dayEntries: [Entry] {
        let key = DayKey.make(selected)
        return entries.filter { $0.dayKey == key }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                PaperBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        CalendarGrid(month: $month, selected: $selected, marked: datesWithEntries)
                        DayTimeline(entries: dayEntries, day: selected, onOpen: open)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 120)
                }

                Button { showEditor = true } label: {
                    Text("+")
                        .font(.title(40))
                        .foregroundStyle(Ink.paper)
                        .frame(width: 68, height: 68)
                        .background {
                            ZStack {
                                Circle().fill(Ink.graphite.opacity(0.15)).offset(x: 3, y: 4)
                                Circle().fill(Ink.tomato)
                                SketchCircle(seed: 5).stroke(Ink.graphite.opacity(0.8), lineWidth: 1.6)
                            }
                        }
                }
                .buttonStyle(.plain)
                .padding(.trailing, 24)
                .padding(.bottom, 24)
                .accessibilityLabel("New entry")
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openEntry) { EntryDetail(entry: $0) }
            .sheet(isPresented: $showEditor) { EntryEditor(entry: nil) }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Day Notes")
                    .font(.title(36))
                    .foregroundStyle(Ink.graphite)
                Squiggle()
                    .stroke(Ink.tomato, lineWidth: 2.5)
                    .frame(width: 150, height: 10)
                    .accessibilityHidden(true)
            }
            Spacer()
            HandButton(title: "settings", color: Ink.pencil) { showSettings = true }
        }
    }

    private func open(_ entry: Entry) {
        guard entry.isLocked else { openEntry = entry; return }
        Task {
            if await Auth.unlock(reason: "Open this locked entry") { openEntry = entry }
        }
    }
}

// MARK: - Calendar

private struct CalendarGrid: View {
    @Binding var month: Date
    @Binding var selected: Date
    let marked: Set<String>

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

    private var weekdays: [String] {
        let symbols = cal.veryShortWeekdaySymbols
        let shift = cal.firstWeekday - 1
        return Array(symbols[shift...] + symbols[..<shift])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HandButton(title: "<") { shiftMonth(-1) }
                    .accessibilityLabel("Previous month")
                Text(month.formatted(.dateTime.month(.wide).year()).lowercased())
                    .font(.hand(24, relativeTo: .title2))
                    .foregroundStyle(Ink.graphite)
                HandButton(title: ">") { shiftMonth(1) }
                    .accessibilityLabel("Next month")
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, d in
                    Text(d.lowercased())
                        .font(.hand(15, relativeTo: .footnote))
                        .foregroundStyle(Ink.pencil)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { index, date in
                    if let date {
                        dayCell(date, index: index)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
    }

    private func dayCell(_ date: Date, index: Int) -> some View {
        let isSelected = cal.isDate(date, inSameDayAs: selected)
        let hasEntries = marked.contains(DayKey.make(date))
        return Button { selected = date } label: {
            Text("\(cal.component(.day, from: date))")
                .font(.hand(18, relativeTo: .body))
                .foregroundStyle(Ink.graphite)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    ZStack {
                        if isSelected {
                            SketchCircle(seed: index + 20, wobble: 2.4)
                                .fill(Ink.marigold.opacity(0.55))
                                .padding(4)
                        }
                        if hasEntries {
                            SketchCircle(seed: index + 60)
                                .stroke(Ink.tomato, lineWidth: 1.8)
                                .padding(4)
                        }
                    }
                    .accessibilityHidden(true)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(hasEntries ? "has entries" : "")
    }

    private func shiftMonth(_ delta: Int) {
        if let next = cal.date(byAdding: .month, value: delta, to: month) { month = next }
    }
}

// MARK: - Timeline

private struct DayTimeline: View {
    let entries: [Entry]
    let day: Date
    let onOpen: (Entry) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide)).lowercased())
                .font(.hand(20, relativeTo: .headline))
                .foregroundStyle(Ink.pencil)
                .padding(.bottom, 10)

            if entries.isEmpty {
                Text("nothing here yet.")
                    .font(.hand(20))
                    .foregroundStyle(Ink.pencil)
                    .padding(.vertical, 8)
            } else {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    TimelineRow(entry: entry, seed: index + 100) { onOpen(entry) }
                }
            }
        }
    }
}

private struct TimelineRow: View {
    let entry: Entry
    let seed: Int
    let action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(entry.createdAt.formatted(date: .omitted, time: .shortened).lowercased())
                .font(.hand(15, relativeTo: .footnote))
                .foregroundStyle(Ink.pencil)
                .frame(width: 64, alignment: .trailing)
                .padding(.top, 4)

            SketchLine(seed: seed, vertical: true)
                .stroke(Ink.graphite.opacity(0.6), lineWidth: 1.6)
                .frame(width: 4)
                .overlay(alignment: .top) {
                    SketchCircle(seed: seed)
                        .fill(Ink.tomato)
                        .frame(width: 11, height: 11)
                        .padding(.top, 8)
                }
                .accessibilityHidden(true)

            Button(action: action) { card }
                .buttonStyle(.plain)
                .padding(.bottom, 18)
        }
    }

    @ViewBuilder
    private var card: some View {
        if entry.isLocked {
            HStack(spacing: 10) {
                Image(systemName: "lock")
                Text("locked. tap to open.")
                    .font(.hand(18))
            }
            .foregroundStyle(Ink.pencil)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sketchBox(seed: seed, fill: Ink.paperDeep)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if let photo = entry.photoFileName {
                    PhotoImage(fileName: photo)
                        .frame(height: 170)
                        .frame(maxWidth: .infinity)
                        .clipShape(SketchRect(seed: seed))
                        .overlay { SketchRect(seed: seed).stroke(Ink.graphite.opacity(0.85), lineWidth: 1.6) }
                }
                if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(.hand(18))
                        .foregroundStyle(Ink.graphite)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
