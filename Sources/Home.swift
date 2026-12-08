import SwiftUI

private enum Screen { case home, sync, clock, verify, duration }

struct HomeView: View {
    @State private var screen = Screen.home
    var body: some View {
        switch screen {
        case .home:
            VStack(alignment: .leading, spacing: 12) {
                Text("Timecode Sync").font(.largeTitle.bold())
                row("Synchroniser le timecode", "Caler le timecode de la caméra sur l’heure du Mac", "arrow.triangle.2.circlepath", .sync)
                row("Comparer les timecodes", "Comparer visuellement le compteur de la FX30 avec celui du Mac", "clock", .clock)
                Divider()
                row("Afficher le timecode sur la FX30", "Retrouver le réglage d’affichage de la FX30", "camera.viewfinder", .verify)
                row("Afficher la durée de la prise", "Voir le temps écoulé depuis le début de la prise", "timer", .duration)
            }.padding(30).frame(width: 620, height: 430)
        case .sync: Wizard { screen = .home }
        case .clock: MacTimecodeView { screen = .home }
        case .verify: VisualGuide(choice: .timecode) { screen = .home }
        case .duration: VisualGuide(choice: .duration) { screen = .home }
        }
    }

    private func row(_ title: String, _ detail: String, _ icon: String, _ target: Screen) -> some View {
        Button { screen = target } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).foregroundStyle(Color.accentColor).font(.title2).frame(width: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.padding(10).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
        }.buttonStyle(.plain)
    }
}

private struct CameraTCPath: View {
    @State private var showingTutorial = false
    private let steps = [
        ("Appuyez sur", "MENU"),
        ("Ouvrez l’onglet", "Réglage"),
        ("Sélectionnez", "Option affichage"),
        ("Ouvrez", "Régl. d’aff. TC/UB"),
        ("Choisissez", "TC")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("Afficher le timecode sur la FX30", systemImage: "camera.viewfinder").font(.headline)
                Spacer()
                Button { showingTutorial = true } label: { Label("Guide illustré", systemImage: "photo.on.rectangle") }
            }
            .sheet(isPresented: $showingTutorial) {
                VisualGuide(choice: .timecode) { showingTutorial = false }
            }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                ForEach(steps.indices, id: \.self) { i in
                    GridRow {
                        Text("\(i + 1)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        Text(steps[i].0).foregroundStyle(.secondary)
                        Text(steps[i].1).fontWeight(.semibold)
                            .foregroundStyle(i == steps.count - 1 ? Color.accentColor : Color.primary)
                    }.accessibilityElement(children: .combine)
                }
            }.font(.system(size: 14))
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct MacTimecodeView: View {
    var closeTitle = "Accueil"
    let home: () -> Void
    static let fps = 25

    static func timecode(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        let c = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let frame = (c.nanosecond ?? 0) * fps / 1_000_000_000
        return String(format: "%02d:%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0, frame)
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack { Button(closeTitle, action: home); Spacer() }
            Spacer()
            Text("Timecode du Mac").font(.title.bold())
            TimelineView(.periodic(from: Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970)), by: 1.0 / Double(Self.fps))) { _ in
                Text(Self.timecode(at: Date()))
                    .font(.system(size: 66, weight: .medium, design: .monospaced))
            }
            Text("Heure locale du Mac · 25 images/s").foregroundStyle(.secondary)
            Spacer()
            CameraTCPath()
        }.padding(24).frame(width: 620, height: 430)
    }
}
