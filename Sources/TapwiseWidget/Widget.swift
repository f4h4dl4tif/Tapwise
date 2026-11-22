import WidgetKit
import SwiftUI
import AppIntents

/// Mirrors the status file the Tapwise app writes.
struct TapwiseState: Codable {
    var listening: Bool
    var status: String
    var profileName: String
    var profileSymbol: String
    var profiles: [P]
    var todayCount: Int
    var updated: Date
    struct P: Codable { var id: String; var name: String; var symbol: String; var active: Bool }

    static var placeholder: TapwiseState {
        TapwiseState(listening: true, status: "Listening", profileName: "Everyday", profileSymbol: "hand.tap.fill",
                     profiles: [.init(id: "1", name: "Everyday", symbol: "hand.tap.fill", active: true),
                                .init(id: "2", name: "Work", symbol: "briefcase.fill", active: false),
                                .init(id: "3", name: "Gaming", symbol: "gamecontroller.fill", active: false),
                                .init(id: "4", name: "Presenting", symbol: "play.rectangle.fill", active: false)],
                     todayCount: 12, updated: Date())
    }

    static func load() -> TapwiseState {
        // The widget is sandboxed, so resolve the real home folder rather than the container.
        let home = String(cString: getpwuid(getuid()).pointee.pw_dir)
        let url = URL(fileURLWithPath: home).appendingPathComponent("Library/Application Support/Tapwise/widget.json")
        guard let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(TapwiseState.self, from: data) else {
            var p = placeholder
            p.status = "Open Tapwise"; p.listening = false; p.todayCount = 0
            return p
        }
        return s
    }
}

struct Entry: TimelineEntry {
    var date: Date
    var state: TapwiseState
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), state: .placeholder) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), state: context.isPreview ? .placeholder : .load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let entry = Entry(date: Date(), state: .load())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct TapwiseWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        let s = entry.state
        Group {
            if family == .systemSmall {
                small(s)
            } else {
                HStack(spacing: 14) {
                    small(s).frame(maxWidth: 130)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PROFILES").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary).tracking(0.6)
                        ForEach(s.profiles.prefix(4), id: \.id) { p in
                            Link(destination: URL(string: "tapwise://profile/\(p.id)")!) {
                                HStack(spacing: 6) {
                                    Image(systemName: p.symbol).font(.system(size: 11, weight: .semibold)).frame(width: 16)
                                    Text(p.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                    Spacer(minLength: 0)
                                    if p.active { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)) }
                                }
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .foregroundStyle(p.active ? Color.white : .primary)
                                .background(RoundedRectangle(cornerRadius: 7).fill(p.active ? Color.blue : Color.primary.opacity(0.06)))
                            }
                        }
                    }
                }
            }
        }
        .containerBackground(for: .widget) { Color(nsColor: .windowBackgroundColor) }
        .widgetURL(URL(string: "tapwise://toggle"))
    }

    private func small(_ s: TapwiseState) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(s.listening ? AnyShapeStyle(Color.blue.gradient) : AnyShapeStyle(Color.gray.opacity(0.4)))
                        .frame(width: 34, height: 34)
                    Image(systemName: s.listening ? "hand.tap.fill" : "hand.raised.slash.fill")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                }
                Spacer()
                Circle().fill(s.listening ? Color.green : Color.secondary).frame(width: 8, height: 8)
            }
            Spacer(minLength: 0)
            Text("Tapwise").font(.system(size: 14, weight: .bold))
            Text(s.status).font(.system(size: 12, weight: .medium)).foregroundStyle(s.listening ? Color.blue : .secondary)
            Label(s.profileName, systemImage: s.profileSymbol).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            Text("\(s.todayCount) taps today").font(.system(size: 10)).foregroundStyle(.tertiary)
        }
    }
}

struct TapwiseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TapwiseWidget", provider: Provider()) { TapwiseWidgetView(entry: $0) }
            .configurationDisplayName("Tapwise")
            .description("See whether Tapwise is listening. Click to turn it on or off; the larger size switches profiles.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Control Center button that toggles Tapwise through its URL command.
@available(macOS 26.0, *)
struct TapwiseControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.tapwise.Tapwise.toggle") {
            ControlWidgetButton(action: OpenURLIntent(URL(string: "tapwise://toggle")!)) {
                Label("Tapwise", systemImage: "hand.tap.fill")
            }
        }
        .displayName("Tapwise")
        .description("Turn tap gestures on or off.")
    }
}

@main
struct TapwiseWidgets: WidgetBundle {
    var body: some Widget {
        TapwiseWidget()
        if #available(macOS 26.0, *) {
            TapwiseControl()
        }
    }
}
