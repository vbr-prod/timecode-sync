import AppKit
import SwiftUI

private enum Screen { case home, sync, clock, verify, duration }

struct HomeView: View {
    @State private var screen = Screen.home
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        switch screen {
        case .home:
            VStack(spacing: 18) {
                ScreenHeader(title: "Timecode Sync")
                VStack(spacing: InterfaceStyle.spacing) {
                    VStack(spacing: 3) {
                        row("Synchroniser le timecode", "Caler le timecode de la caméra sur l’heure du Mac", "arrow.triangle.2.circlepath", .sync)
                        row("Comparer les timecodes", "Comparer visuellement le compteur de la FX30 avec celui du Mac", "clock", .clock)
                    }
                    .padding(6)
                    .controlPanel()
                    VStack(spacing: 3) {
                        row("Afficher le timecode sur la FX30", "Retrouver le réglage d’affichage de la FX30", "camera.viewfinder", .verify)
                        row("Afficher la durée de la prise", "Voir le temps écoulé depuis le début de la prise", "timer", .duration)
                    }
                    .padding(6)
                    .controlPanel()
                }
                .frame(maxWidth: 496)
                Spacer(minLength: 0)
                brandLogo
            }
            .padding(.top, 12)
            .frame(maxHeight: .infinity, alignment: .top)
            .workspaceFrame()
        case .sync: Wizard { screen = .home }
        case .clock: MacTimecodeView { screen = .home }
        case .verify: VisualGuide(choice: .timecode) { screen = .home }
        case .duration: VisualGuide(choice: .duration) { screen = .home }
        }
    }

    @ViewBuilder
    private var brandLogo: some View {
        let name = colorScheme == .dark ? "InfluxProdLight" : "InfluxProdDark"
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: 108)
                .accessibilityLabel(Text("/influxProd"))
        }
    }

    private func row(_ title: String, _ detail: String, _ icon: String, _ target: Screen) -> some View {
        Button { screen = target } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 34, height: 34)
                    .background(InterfaceStyle.control, in: RoundedRectangle(cornerRadius: InterfaceStyle.controlRadius))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 12)).foregroundStyle(InterfaceStyle.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(InterfaceStyle.muted)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 11)
        }.buttonStyle(ConsoleButtonStyle(kind: .row))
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
        VStack(alignment: .leading, spacing: InterfaceStyle.spacing) {
            HStack {
                Label("Afficher le timecode sur la FX30", systemImage: "camera.viewfinder")
                    .font(InterfaceStyle.heading)
                Spacer()
                Button { showingTutorial = true } label: { Label("Guide illustré", systemImage: "photo.on.rectangle") }
                    .buttonStyle(ConsoleButtonStyle())
            }
            .sheet(isPresented: $showingTutorial) {
                VisualGuide(choice: .timecode) { showingTutorial = false }
            }
            Rectangle().fill(InterfaceStyle.line).frame(height: 1).accessibilityHidden(true)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 3) {
                ForEach(steps.indices, id: \.self) { i in
                    GridRow {
                        Text("\(i + 1)")
                            .font(InterfaceStyle.caption.monospacedDigit())
                            .frame(width: 22, height: 20)
                            .foregroundStyle(InterfaceStyle.muted)
                            .background(InterfaceStyle.control, in: RoundedRectangle(cornerRadius: 5))
                        Text(steps[i].0).foregroundStyle(InterfaceStyle.muted)
                        Text(steps[i].1).fontWeight(.semibold)
                            .foregroundStyle(i == steps.count - 1 ? InterfaceStyle.accent : Color.primary)
                    }.accessibilityElement(children: .combine)
                }
            }.font(.system(size: 13))
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .controlPanel()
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
        VStack(spacing: 12) {
            ScreenHeader(title: "Timecode du Mac", backTitle: closeTitle, back: home)
            VStack(spacing: 4) {
                TimelineView(.periodic(from: Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970)), by: 1.0 / Double(Self.fps))) { _ in
                    Text(Self.timecode(at: Date()))
                        .font(.system(size: 66, weight: .medium, design: .monospaced))
                }
                Text("Heure locale du Mac · 25 images/s")
                    .font(.system(size: 12))
                    .foregroundStyle(InterfaceStyle.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .controlPanel()
            CameraTCPath()
        }
        .workspaceFrame()
    }
}
