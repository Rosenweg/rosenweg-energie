// SPDX-License-Identifier: GPL-3.0-or-later
//
// Widget "Solar jetzt" (Entscheid E8 b): Produktion, Einspeisung bzw. Bezug und
// Eigenverbrauch der Solaranlage. Offene Daten ohne Anmeldung: das Widget fragt
// selbst /api/energy/anlagen und die Live-Abfrage der ersten Anlage ab (nichts
// fest auf Haus 9). iOS entscheidet, wann es neu laedt (angefragt: alle 15 min).
// Grenze: verteilt wird iOS erst mit dem Apple Developer Program.
import SwiftUI
import WidgetKit

private let api = URL(string: "https://rosenweg4303.ch")!

struct SolarStand: TimelineEntry {
    let date: Date
    let titel: String
    let produktionW: Double?
    let netzW: Double
    let eigenProzent: Int
}

private func leistung(_ w: Double) -> String {
    abs(w) >= 1000 ? String(format: "%.2f kW", w / 1000) : "\(Int(w.rounded())) W"
}

private func json(_ pfad: String) async throws -> Any {
    var r = URLRequest(url: URL(string: pfad, relativeTo: api)!)
    r.timeoutInterval = 10
    r.setValue("application/json", forHTTPHeaderField: "Accept")
    let (daten, antwort) = try await URLSession.shared.data(for: r)
    guard let h = antwort as? HTTPURLResponse, (200..<300).contains(h.statusCode) else { throw URLError(.badServerResponse) }
    return try JSONSerialization.jsonObject(with: daten)
}

private func abfragen() async -> SolarStand {
    do {
        let anlagen = try await json("/api/energy/anlagen") as? [[String: Any]] ?? []
        guard let a = anlagen.first(where: { $0["live"] is String }), let live = a["live"] as? String else {
            return SolarStand(date: Date(), titel: "Solar jetzt", produktionW: nil, netzW: 0, eigenProzent: 0)
        }
        let s = try await json(live) as? [String: Any] ?? [:]
        return SolarStand(
            date: Date(),
            titel: a["name"] as? String ?? "Solaranlage",
            produktionW: (s["production_w"] as? NSNumber)?.doubleValue ?? 0,
            netzW: (s["grid_w"] as? NSNumber)?.doubleValue ?? 0,
            eigenProzent: (s["self_pct"] as? NSNumber)?.intValue ?? 0
        )
    } catch {
        return SolarStand(date: Date(), titel: "Solar jetzt", produktionW: nil, netzW: 0, eigenProzent: 0)
    }
}

struct SolarQuelle: TimelineProvider {
    func placeholder(in context: Context) -> SolarStand {
        SolarStand(date: Date(), titel: "Solaranlage", produktionW: 3920, netzW: -1840, eigenProzent: 53)
    }

    func getSnapshot(in context: Context, completion: @escaping (SolarStand) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(await abfragen()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SolarStand>) -> Void) {
        Task {
            let s = await abfragen()
            completion(Timeline(entries: [s], policy: .after(Date().addingTimeInterval(15 * 60))))
        }
    }
}

struct SolarAnsicht: View {
    let stand: SolarStand

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(stand.titel).font(.caption).lineLimit(1)
            if let p = stand.produktionW {
                Text(leistung(p)).font(.title).bold().minimumScaleFactor(0.6)
                Text(stand.netzW < 0 ? "Einspeisung \(leistung(-stand.netzW))" : "Bezug \(leistung(stand.netzW))").font(.caption)
                Text("Eigenverbrauch \(stand.eigenProzent) %").font(.caption2)
                Text(stand.date, style: .time).font(.caption2).opacity(0.8)
            } else {
                Text("–").font(.title).bold()
                Text("Keine Verbindung").font(.caption)
            }
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(Grund())
    }
}

/// Rosenweg-Rot als Grund; ab iOS 17 als containerBackground.
struct Grund: ViewModifier {
    private let rot = Color(red: 0xD6 / 255, green: 0x28 / 255, blue: 0x28 / 255)

    func body(content: Content) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(rot, for: .widget)
        } else {
            content.padding().background(rot)
        }
    }
}

@main
struct SolarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SolarJetzt", provider: SolarQuelle()) { stand in
            SolarAnsicht(stand: stand)
        }
        .configurationDisplayName("Solar jetzt")
        .description("Produktion, Einspeisung und Eigenverbrauch der Solaranlage.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
