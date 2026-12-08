import SwiftUI

private enum Screen { case home, sync, clock, verify, duration }

struct HomeView: View {
    @State private var screen = Screen.home
    var body: some View {
        switch screen {
        case .home:
            VStack(alignment: .leading, spacing: 12) {
                Text("TC Sync").font(.largeTitle.bold())
                row("Sync TC", "Régler la FX30 à l’heure du Mac", "arrow.triangle.2.circlepath", .sync)
                row("Lecture TC", "Comparer le TC de la FX30 à l’heure locale du Mac", "clock", .clock)
                Divider()
                row("Afficher le TC sur la caméra", "Retrouver le réglage d’affichage de la FX30", "camera.viewfinder", .verify)
                row("Afficher la durée du rush", "Voir le temps écoulé depuis le début de la prise", "timer", .duration)
            }.padding(30).frame(width: 620, height: 430)
        case .sync: Wizard { screen = .home }
        case .clock: MacTimecodeView { screen = .home }
        case .verify:
            VStack(spacing: 18) {
                Text("Afficher le TC sur la FX30").font(.title.bold())
                Text("MENU → Réglage → Option affichage → Régl. d’aff. TC/UB → TC").font(.headline)
                Text("Revenez à l’écran de prise de vue. Pour retrouver la durée de la prise, choisissez Durée dans le même menu.")
                Button("Accueil") { screen = .home }
            }.multilineTextAlignment(.center).padding(24).frame(width: 620, height: 430)
        case .duration: Guide { screen = .home }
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

struct MacTimecodeView: View {
    let home: () -> Void
    static let fps = 25

    static func timecode(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        let c = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let frame = (c.nanosecond ?? 0) * fps / 1_000_000_000
        return String(format: "%02d:%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0, frame)
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack { Button("Accueil", action: home); Spacer() }
            Spacer()
            Text("Lecture TC").font(.title.bold())
            TimelineView(.periodic(from: Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970)), by: 1.0 / Double(Self.fps))) { _ in
                Text(Self.timecode(at: Date()))
                    .font(.system(size: 66, weight: .medium, design: .monospaced))
            }
            Text("Heure locale du Mac · 25 images/s").foregroundStyle(.secondary)
            Spacer()
            Text("Sur la FX30, choisissez TC dans Régl. d’aff. TC/UB et comparez les deux écrans.")
                .multilineTextAlignment(.center)
        }.padding(24).frame(width: 620, height: 430)
    }
}

private struct Guide: View {
    let home: () -> Void
    @State private var page = 0

    var body: some View {
        let steps = [
            ("Ouvrir les options d’affichage", "Appuyez sur MENU et ouvrez Réglage → Option affichage."),
            ("Choisir Durée", "Ouvrez Régl. d’aff. TC/UB et sélectionnez Durée."),
            ("Revenir à la prise de vue", "Pendant le prochain enregistrement, le compteur à l’écran indiquera le temps écoulé depuis le début du rush.")
        ]
        VStack(spacing: 16) {
            HStack {
                Button("Accueil", action: home)
                Spacer()
                Text("Étape \(page + 1) sur \(steps.count)").foregroundStyle(.secondary)
            }
            Text(steps[page].0).font(.title.bold())
            Text(steps[page].1)
            Spacer()
            HStack {
                if page > 0 { Button("Précédent") { page -= 1 } }
                Spacer()
                if page + 1 < steps.count { Button("Suivant") { page += 1 }.buttonStyle(.borderedProminent) }
                else { Button("Terminer", action: home).buttonStyle(.borderedProminent) }
            }
        }.multilineTextAlignment(.center).padding(24).frame(width: 620, height: 430)
    }
}
