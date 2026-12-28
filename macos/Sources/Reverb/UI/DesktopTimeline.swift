import SwiftUI

struct ScrubSession {
    let origin: Double
    let startX: CGFloat
    private(set) var dragging = false
    private(set) var cancelled = false
    private(set) var preview: Double

    init(origin: Double, x: CGFloat, width: CGFloat) {
        self.origin = origin
        startX = x
        preview = Self.fraction(x, width)
    }

    static func fraction(_ x: CGFloat, _ width: CGFloat) -> Double {
        width > 0 ? min(1, max(0, x / width)) : 0
    }

    mutating func move(to x: CGFloat, width: CGFloat) {
        guard !cancelled else { return }
        if abs(startX - x) >= 3 { dragging = true }
        if dragging { preview = Self.fraction(x, width) }
    }

    mutating func cancel() {
        cancelled = true
        preview = origin
    }

    func destination(duration: Int) -> Int? {
        guard !cancelled, duration > 0 else { return nil }
        return Int(preview * Double(duration))
    }
}

/// 预览与播放位置分开，整次手势只在抬手时向播放器发一次定位。
struct DesktopTimeline: View {
    let episode: Episode
    let duration: Int
    let position: Int
    let accent: Color
    @ObservedObject var chapters: ChapterStore
    let seek: (Int) -> Void

    @State private var hover: Double?
    @State private var session: ScrubSession?
    @State private var escapeMonitor: Any?
    @GestureState private var pressed = false

    private var progress: Double {
        ScrubSession.fraction(CGFloat(position), CGFloat(duration))
    }

    private var target: Double? {
        if let session { return session.cancelled ? nil : session.preview }
        return hover
    }

    private func removeMonitor() {
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
        escapeMonitor = nil
    }

    private func cancel() {
        session?.cancel()
        hover = nil
        removeMonitor()
    }

    private func gesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($pressed) { _, down, _ in down = true }
            .onChanged { value in
                if session == nil {
                    session = ScrubSession(origin: progress, x: value.startLocation.x, width: width)
                    escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                        guard event.keyCode == 53 else { return event }
                        cancel()
                        return nil
                    }
                }
                session?.move(to: value.location.x, width: width)
            }
            .onEnded { value in
                session?.move(to: value.location.x, width: width)
                if let ms = session?.destination(duration: duration) { seek(ms) }
                session = nil
                removeMonitor()
            }
    }

    @ViewBuilder private func bubble(_ fraction: Double, width: CGFloat) -> some View {
        let ms = Int(fraction * Double(duration))
        let index = chapters.index(atMs: ms)
        let chapter = chapters.episodeId == episode.id && chapters.chapters.indices.contains(index)
            ? chapters.chapters[index].title : ""
        HStack(spacing: 8) {
            Text(Fmt.clock(ms)).fontWeight(.semibold).monospacedDigit()
            if !chapter.isEmpty { Text(chapter).lineLimit(1) }
            if session?.dragging == true {
                Text("Esc 取消").foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(.regularMaterial, in: Capsule())
        .overlay { Capsule().strokeBorder(Color.primary.opacity(0.12)) }
        .frame(width: 320)
        .position(x: min(width - 160, max(160, width * fraction)), y: -23)
        .allowsHitTesting(false)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                Capsule().fill(accent)
                    .frame(width: width * (session?.preview ?? progress))
                if let drag = session, drag.dragging && !drag.cancelled {
                    Circle().strokeBorder(.primary, lineWidth: 1.5)
                        .background(Circle().fill(.background))
                        .frame(width: 9, height: 9)
                        .offset(x: (width - 9) * drag.origin)
                }
                if let target {
                    Circle().fill(accent)
                        .frame(width: 11, height: 11)
                        .offset(x: (width - 11) * target)
                }
            }
            .frame(height: target == nil ? 2 : 5)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): hover = ScrubSession.fraction(point.x, width)
                case .ended: hover = nil
                }
            }
            .gesture(gesture(width: width))
            .overlay { if let target { bubble(target, width: width) } }
        }
        .frame(height: 14)
        .pointingHandCursor()
        .task(id: target != nil) {
            guard target != nil, !episode.chaptersUrl.isEmpty else { return }
            await chapters.load(episode: episode)
        }
        .onChange(of: pressed) { down in
            if !down { session = nil; removeMonitor() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            cancel()
        }
        .onDisappear { cancel() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("播放进度"))
        .accessibilityValue(Text(Fmt.clock(position)))
        .accessibilityAdjustableAction { direction in
            seek(min(duration, max(0, position + (direction == .increment ? 15000 : -15000))))
        }
    }
}
