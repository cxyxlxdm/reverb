import SwiftUI

struct StampCalendar {
    let calendar: Calendar
    var months: [Int: [Int: [Stamp]]] = [:]
    var unknown: [Stamp] = []

    init(_ stamps: [Stamp], zone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        calendar = cal
        var seen = Set<String>()
        for stamp in stamps where seen.insert(stamp.episodeId).inserted {
            let t = stamp.createdAt
            let seconds = t >= 100_000_000_000 ? t / 1000 : t
            guard seconds > 0, seconds < 253402300800 else { unknown.append(stamp); continue }
            let d = Date(timeIntervalSince1970: seconds)
            let key = cal.component(.year, from: d) * 100 + cal.component(.month, from: d)
            months[key, default: [:]][cal.component(.day, from: d), default: []].append(stamp)
        }
    }

    func slots(_ month: Int) -> [Int] {
        guard let start = calendar.date(from: DateComponents(year: month/100, month: month%100, day: 1)),
              let days = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let offset = (calendar.component(.weekday, from: start) + 5) % 7
        return Array(repeating: 0, count: offset) + Array(days)
    }
}

struct StampMonthView: View {
    @ObservedObject var store: StampStore
    @EnvironmentObject private var env: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var day: Int?
    @State private var preview = false

    private func title(_ key: Int) -> String { String(format: "%04d · %02d", key/100, key%100) }

    var body: some View {
        let book = StampCalendar(store.stamps)
        let keys = book.months.keys.sorted(by: >)
        let key = selected ?? keys.first ?? 0
        let days = book.months[key] ?? [:]
        let active = day ?? days.keys.max() ?? 0
        return VStack {
            HStack {
                #if os(iOS)
                Button("完成") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Text("听觉印谱").font(.headline)
                Spacer()
                #endif
                Menu {
                    ForEach(keys, id: \.self) { k in Button(title(k)) { select(k) } }
                    if !book.unknown.isEmpty { Button("日期未知") { select(0) } }
                } label: {
                    if key == 0 { Text("日期未知") } else { Text(title(key)) }
                    Image(systemName: "chevron.down")
                }.accessibilityIdentifier("month.menu")
            }.padding(.horizontal)
            ScrollView {
                if key != 0 {
                    StampGrid(book: book, month: key, selected: active) { day = $0 }
                    Button { preview = true } label: { Label("导出本月印谱", systemImage: "photo") }
                        .buttonStyle(.bordered).accessibilityIdentifier("month.export")
                        #if os(iOS)
                        .sheet(isPresented: $preview) {
                            SharePosterPreview(title: "听觉印谱", name: "reverb-month.png",
                                               caption: NSLocalizedString("听觉印谱", comment: "") + " · " + title(key)) { branded in
                                StampMonthPoster(book: book, month: key, title: title(key), branded: branded)
                            }
                        }
                        #endif
                }
                Divider()
                ForEach(key == 0 ? book.unknown : days[active] ?? []) { stamp in
                    detail(stamp)
                }
            }.padding(.horizontal, 12)
        }
        .padding(.vertical, 16)
        #if os(macOS)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("听觉印谱")
        .onExitCommand { dismiss() }
        .navigationDestination(isPresented: $preview) {
            MonthExport(store: store, key: key, title: title(key))
        }
        #endif
    }

    private func select(_ key: Int) {
        selected = key
        day = nil
    }

    private func detail(_ stamp: Stamp) -> some View {
        let id = stamp.episodeId
        let notes = env.notes.notes.filter { $0.episode.id == id }
        let known = env.history.history.first { $0.episode.id == id }?.episode ?? notes.first?.episode
        let saved = env.favorites.favorites.first { $0.id == id } ?? env.downloads.downloads.first { $0.episode.id == id }?.episode
        let current = env.player.current
        let ep = known ?? saved ?? env.inbox.episodes.first { $0.id == id } ?? (current?.id == id ? current : nil)
        return VStack(alignment: .leading, spacing: 6) {
            Text(stamp.seal + "  " + stamp.title).font(.headline)
            Text(stamp.podcastTitle).font(.caption).foregroundStyle(.secondary)
            ForEach(notes) { note in Text(note.text).textSelection(.enabled) }
            if let ep {
                Button {
                    if current?.id != id || !env.player.isPlaying { env.player.playOrToggle(ep) }
                    dismiss()
                } label: {
                    Label("播放单集", systemImage: "play.circle")
                }.buttonStyle(.bordered)
            } else { Text("本机已无此单集").font(.caption).foregroundStyle(.secondary) }
            Divider()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StampMonthPoster: View {
    let book: StampCalendar
    let month: Int
    let title: String
    let branded: Bool

    var body: some View {
        VStack(spacing: 18) {
            Text(title).font(.title.bold())
            StampGrid(book: book, month: month)
            if branded { ShareFooter().foregroundStyle(.black) }
        }.padding(24).frame(width: 400).background(Color.white)
            .environment(\.colorScheme, .light).dynamicTypeSize(.medium)
    }
}

private struct StampGrid: View {
    let book: StampCalendar
    let month: Int
    var selected: Int? = nil
    var select: ((Int) -> Void)? = nil
    @Environment(\.locale) private var locale

    var body: some View {
        let days = book.months[month] ?? [:]
        let slots = book.slots(month)
        let weekdays: [String] = {
            var calendar = book.calendar
            calendar.locale = locale
            return calendar.veryShortStandaloneWeekdaySymbols
        }()
        return Grid(horizontalSpacing: 2, verticalSpacing: 4) {
            GridRow {
                ForEach(0..<7, id: \.self) { i in
                    Text(weekdays[(i+1)%7]).font(.caption).foregroundStyle(.secondary)
                }
            }
            ForEach(0..<((slots.count+6)/7), id: \.self) { row in
                GridRow {
                    ForEach(0..<7, id: \.self) { col in
                        let index = row*7+col
                        let n = index < slots.count ? slots[index] : 0
                        let records = days[n] ?? []
                        if selected != nil && !records.isEmpty {
                            Button { select?(n) } label: { cell(n, records, selected == n) }
                                .buttonStyle(.plain).accessibilityIdentifier("month.day.\(n)")
                        } else { cell(n, records, false) }
                    }
                }
            }
        }
    }

    private func cell(_ n: Int, _ records: [Stamp], _ active: Bool) -> some View {
        VStack(spacing: 3) {
            if n > 0 { Text(String(n)).font(.system(size: 12)).foregroundStyle(.secondary) }
            if let item = records.first {
                Text(String(item.seal.prefix(1)) + (records.count > 1 ? " ×\(records.count)" : ""))
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(red: 0.71, green: 0.32, blue: 0.21)).minimumScaleFactor(0.5).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .top)
        .background(Color.accentColor.opacity(active ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
    }
}
