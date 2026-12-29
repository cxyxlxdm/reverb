import SwiftUI

struct AudioMark: Identifiable, Equatable {
    let id: String
    let ms: Int
    let title: String
    let note: Bool

    static func sorted(episode: Episode, duration: Int, notes: [EpisodeNote], chapters: [Chapter]) -> [AudioMark] {
        let own = notes.filter { $0.episode.id == episode.id && $0.episode.audioUrl == episode.audioUrl }
        let rows = own.map { AudioMark(id: "n" + $0.id, ms: $0.positionMs, title: $0.text, note: true) }
        let sections = chapters.enumerated().map {
            AudioMark(id: "c" + String($0.offset), ms: $0.element.startMs, title: $0.element.title, note: false)
        }
        return (rows + sections).filter { $0.ms >= 0 && $0.ms <= duration }
            .sorted { ($0.ms, $0.id) < ($1.ms, $1.id) }
    }

    static func groups(_ marks: [AudioMark], span: Int, width: CGFloat) -> [[AudioMark]] {
        let gap = 14 * Double(span) / Double(max(1, width))
        var items: [[AudioMark]] = []
        for mark in marks {
            if let first = items.last?.first, Double(mark.ms - first.ms) < gap {
                items[items.count - 1].append(mark)
            } else { items.append([mark]) }
        }
        return items
    }

    static func hit(_ groups: [[AudioMark]], at ms: Int, span: Int, width: CGFloat) -> [AudioMark] {
        let distance = 10 * Double(span) / Double(max(1, width))
        return groups.min { abs($0[0].ms - ms) < abs($1[0].ms - ms) }
            .flatMap { Double(abs($0[0].ms - ms)) <= distance ? $0 : nil } ?? []
    }
}

struct MarkedTrack: View {
    let marks: [AudioMark]
    let duration: Int
    let position: Int
    let accent: Color
    var compact = false
    let seek: (Int) -> Void

    @State private var choices: [AudioMark] = []
    @State private var start: CGPoint?
    @State private var current: CGPoint?
    @State private var center: Int?
    @State private var hold: Task<Void, Never>?
    @State private var cancelled = false
    @GestureState private var touching = false
    #if os(macOS)
    @State private var monitor: Any?
    @State private var hover: CGFloat?
    #endif

    private func reset() {
        hold?.cancel()
        hold = nil
        start = nil
        current = nil
        center = nil
        cancelled = false
        #if os(macOS)
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        #endif
    }

    private func target(x: CGFloat, width: CGFloat) -> Int {
        let ms: Double
        if let center, let start {
            ms = Double(center) + (x - start.x) / max(1, width) * 60_000
        } else {
            ms = x / max(1, width) * Double(duration)
        }
        return max(0, min(duration, Int(ms.rounded())))
    }

    private func nearby(_ ms: Int, width: CGFloat, groups: [[AudioMark]]) -> [AudioMark] {
        if center == nil { return AudioMark.hit(groups, at: ms, span: duration, width: width) }
        let fine = AudioMark.groups(marks, span: 60_000, width: width * 2)
        return AudioMark.hit(fine, at: ms, span: 60_000, width: width * 2)
    }

    private func drag(_ width: CGFloat, groups: [[AudioMark]]) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($touching) { _, pressed, _ in pressed = true }
            .onChanged { value in
                if start == nil {
                    start = value.startLocation
                    let ms = target(x: value.startLocation.x, width: width)
                    let anchor = nearby(ms, width: width, groups: groups).first?.ms ?? ms
                    hold = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 380_000_000)
                        if !Task.isCancelled && !cancelled && start != nil { center = anchor }
                    }
                    #if os(macOS)
                    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                        guard event.keyCode == 53 else { return event }
                        cancelled = true
                        return nil
                    }
                    #endif
                }
                if abs(value.translation.width) > 6 { hold?.cancel() }
                if value.translation.height > 42 { cancelled = true }
                current = value.location
            }
            .onEnded { value in
                defer { reset() }
                guard !cancelled, value.translation.height <= 42 else { return }
                let ms = target(x: value.location.x, width: width)
                let hit = nearby(ms, width: width, groups: groups)
                if center == nil && abs(value.translation.width) > 6 { seek(ms) }
                else if hit.count > 1 { choices = hit }
                else { seek(hit.first?.ms ?? ms) }
            }
    }

    private func symbol(_ group: [AudioMark]) -> some View {
        let note = group.contains { $0.note }
        return RoundedRectangle(cornerRadius: 1)
            .fill(note ? accent : Color.primary)
            .frame(width: note ? 9 : 2, height: note ? 9 : 14)
            .rotationEffect(.degrees(note ? 45 : 0))
            .overlay { if group.count > 1 { Circle().fill(.background).frame(width: 4, height: 4) } }
    }

    private func ticks(_ groups: [[AudioMark]], low: Int, high: Int, width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            ForEach(groups.indices, id: \.self) { i in
                let ms = groups[i][0].ms
                if ms >= low && ms <= high {
                    let offset = CGFloat(ms - low) / CGFloat(max(1, high - low))
                    symbol(groups[i]).position(x: (width - 12) * offset + 6, y: 8)
                }
            }
        }.frame(width: width, height: 16).allowsHitTesting(false)
    }

    @ViewBuilder private func preview(_ ms: Int, width: CGFloat, groups: [[AudioMark]]) -> some View {
        let mark = nearby(ms, width: width, groups: groups).first
        let title = mark?.title ?? marks.last { !$0.note && $0.ms <= ms }?.title
        VStack(spacing: 5) {
            HStack {
                Text(Fmt.clock(mark?.ms ?? ms)).monospacedDigit().fontWeight(.semibold)
                if let title { Text(title).lineLimit(2) }
            }
            if let center {
                let low = max(0, center - 30_000)
                let high = min(duration, center + 30_000)
                let size = max(1, width - 24)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.3)).frame(height: 2)
                    ticks(AudioMark.groups(marks, span: high - low, width: size), low: low, high: high, width: size)
                    Rectangle().fill(.primary).frame(width: 2, height: 18)
                        .offset(x: (size - 2) * CGFloat(ms - low) / CGFloat(max(1, high - low)))
                }
                HStack {
                    Text(Fmt.clock(low))
                    Spacer()
                    Text("松手跳转，向下滑动取消")
                    Spacer()
                    Text(Fmt.clock(high))
                }.font(.caption)
            }
        }
        .font(.callout)
        .padding(12)
        .frame(width: width)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .allowsHitTesting(false)
    }

    var body: some View {
        HStack(spacing: 4) {
            GeometryReader { geo in
                let width = geo.size.width
                let groups = AudioMark.groups(marks, span: duration, width: width)
                let fraction = min(1, max(0, Double(position) / Double(max(1, duration))))
                ZStack(alignment: .leading) {
                    Capsule().fill(accent.opacity(0.18)).frame(height: 4)
                    Capsule().fill(accent).frame(width: width * fraction, height: 4)
                    ticks(groups, low: 0, high: duration, width: width)
                    Circle().fill(accent).overlay { Circle().strokeBorder(.background, lineWidth: 2) }
                        .frame(width: compact ? 10 : 16, height: compact ? 10 : 16)
                        .offset(x: (width - (compact ? 10 : 16)) * fraction)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(drag(width, groups: groups))
                #if os(macOS)
                .onContinuousHover { phase in
                    if case .active(let point) = phase { hover = point.x } else { hover = nil }
                }
                .pointingHandCursor()
                #endif
                .overlay(alignment: .bottom) {
                    if let current, !cancelled {
                        preview(target(x: current.x, width: width), width: width, groups: groups)
                            .fixedSize(horizontal: false, vertical: true).offset(y: -geo.size.height)
                    }
                    #if os(macOS)
                    if current == nil, let hover {
                        preview(target(x: hover, width: width), width: min(360, width), groups: groups)
                            .fixedSize(horizontal: false, vertical: true).offset(y: -geo.size.height)
                    }
                    #endif
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("播放进度"))
            .accessibilityValue(Text(Fmt.clock(position)))
            .accessibilityAdjustableAction { direction in
                seek(min(duration, max(0, position + (direction == .increment ? 15000 : -15000))))
            }
            .accessibilityIdentifier("player.markedTrack")
            Button { choices = marks } label: {
                Image(systemName: "list.bullet.indent").frame(width: compact ? 26 : 44, height: compact ? 18 : 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("章节与批注"))
            .accessibilityIdentifier("player.marks")
            .help(Text("章节与批注"))
        }
        .frame(height: compact ? 18 : 44)
        .onChange(of: touching) { if !$0 { reset() } }
        .onDisappear { reset() }
        #if os(macOS)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            if start != nil { cancelled = true }
        }
        #endif
        .sheet(isPresented: Binding(get: { !choices.isEmpty }, set: { if !$0 { choices = [] } })) {
            VStack(alignment: .leading) {
                HStack {
                    Text("章节与批注").font(.headline)
                    Spacer()
                    Button("完成") { choices = [] }
                }.padding()
                List(choices) { mark in
                    Button {
                        choices = []
                        seek(mark.ms)
                    } label: {
                        HStack {
                            Image(systemName: mark.note ? "diamond.fill" : "text.book.closed")
                                .accessibilityLabel(mark.note ? Text("批注") : Text("章节"))
                            Text(Fmt.clock(mark.ms)).monospacedDigit()
                            Text(mark.title).lineLimit(4)
                            Spacer()
                        }.contentShape(Rectangle()).padding(.vertical, 6)
                    }.buttonStyle(.plain).accessibilityIdentifier("mark." + mark.id)
                }
            }
            #if os(macOS)
            .frame(minWidth: 420, minHeight: 330)
            .neutralInitialFocus()
            #else
            .presentationDetents([.medium, .large])
            #endif
        }
    }
}
