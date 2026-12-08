import SwiftUI

enum ClockText {
    static func local(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.hour,.minute,.second], from: date)
        return String(format: "%02d:%02d:%02d", c.hour!, c.minute!, c.second!)
    }

    static func seconds(_ text: String) -> Int? {
        let fields = text.split(separator: ":", omittingEmptySubsequences: false)
        guard fields.count == 3, fields.allSatisfy({ $0.count == 2 && $0.allSatisfy { "0123456789".contains($0) } }),
              let h = Int(fields[0]), let m = Int(fields[1]), let s = Int(fields[2]),
              h < 24, m < 60, s < 60 else { return nil }
        return h * 3600 + m * 60 + s
    }

    static func difference(camera: String, mac: String) -> String {
        guard let a = seconds(String(camera.prefix(8))), let b = seconds(mac) else { return "Mesure indisponible" }
        let delta = (a - b + 129600) % 86400 - 43200
        if delta == 0 { return "Même heure à la seconde affichée" }
        return "Caméra en " + (delta > 0 ? "avance" : "retard") + " d’environ \(abs(delta)) s"
    }
}

private struct MacClock: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { tick in
            VStack(spacing: 3) {
                Text(ClockText.local(tick.date)).font(.system(size: 36, weight: .medium, design: .monospaced))
                Text("Heure locale du Mac").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private enum Screen { case home, sync, read, verify, freeRun }

struct HomeView: View {
    @State private var screen = Screen.home
    var body: some View {
        switch screen {
        case .home:
            VStack(alignment: .leading, spacing: 12) {
                Text("TC Sync").font(.largeTitle.bold())
                row("Sync TC", "Régler la FX30 à l’heure du Mac", "arrow.triangle.2.circlepath", .sync)
                row("Lecture TC", "Lire le compteur et mesurer le décalage", "clock", .read)
                Divider()
                row("Vérifier le TC sur la caméra", "Comparer l’écran de la FX30 à l’horloge du Mac", "camera.viewfinder", .verify)
                row("Activer Free Run", "Régler le compteur pour qu’il avance entre les prises", "timer", .freeRun)
            }.padding(30).frame(width: 620, height: 430)
        case .sync: Wizard { screen = .home }
        case .read: ReadView(home: { screen = .home }, verify: { screen = .verify })
        case .verify, .freeRun: Guide(freeRun: screen == .freeRun, home: { screen = .home })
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

private struct ReadView: View {
    let home: () -> Void
    let verify: () -> Void
    @State private var result = Outcome.ready

    var body: some View {
        VStack(spacing: 18) {
            HStack { Button("Accueil", action: home).disabled(result == .busy); Spacer() }
            Text("Lecture TC").font(.title.bold())
            MacClock()
            Divider()
            switch result {
            case .busy: ProgressView("Lecture de la FX30…")
            case let .measured(camera, mac):
                Text("FX30   \(camera)     ·     Mac   \(mac)").monospacedDigit()
                Text(ClockText.difference(camera: camera, mac: mac)).font(.headline)
                Text("Mesure à la réception de l’image USB, à la seconde près.").font(.caption)
            case let .failure(message): Text(message).multilineTextAlignment(.center)
            default: Text("Relever le TC transmis par la caméra et le comparer à l’heure du Mac au même instant.").multilineTextAlignment(.center)
            }
            if result != .busy {
                Button("Lire le TC par USB") {
                    result = .busy
                    Task { result = await CameraJob.run(bundle: Bundle.main.bundleURL, reading: true) }
                }.buttonStyle(.borderedProminent)
                Button("Comparaison visuelle", action: verify)
            }
            Spacer()
        }.padding(24).frame(width: 620, height: 430)
    }
}

private struct Guide: View {
    let freeRun: Bool
    let home: () -> Void
    @State private var page = 0
    @State private var target = ""
    @State private var observation: String?
    private let displayMenu = "MENU → Réglage → Option affichage → Régl. d’aff. TC/UB"

    var body: some View {
        let headings = freeRun ? ["Ouvrir TC/UB", "Choisir Preset", "Activer Free Run", "Vérifier le compteur"] :
            ["Afficher le TC", "Comparer les horloges", "Retrouver la durée du rush"]
        VStack(spacing: 16) {
            HStack {
                Button("Accueil", action: home)
                Spacer()
                Text("Étape \(page + 1) sur \(headings.count)").foregroundStyle(.secondary)
            }
            Text(headings[page]).font(.title.bold())
            if freeRun {
                Text(["Sur la FX30 en mode film, ouvrez MENU → Prise de vue → TC/UB.",
                      "Ouvrez Time Code Make et choisissez Preset pour utiliser la valeur donnée par TC Sync.",
                      "Revenez à TC/UB, ouvrez Time Code Run et choisissez Free Run.",
                      "Choisissez TC dans Régl. d’aff. TC/UB. Revenez en prise de vue et observez le compteur avancer même hors REC. Remettez ensuite l’affichage sur Durée."][page])
            } else if page == 1 {
                MacClock()
                Text("Saisissez une prochaine seconde du TC de la caméra. Au moment où elle apparaît, cliquez sur le bouton.")
                TextField("HH:MM:SS", text: $target).frame(width: 116).multilineTextAlignment(.center)
                    .onChange(of: target) { _ in observation = nil }
                Button("La caméra atteint cette heure") { observation = ClockText.local(Date()) }
                    .disabled(ClockText.seconds(target) == nil).buttonStyle(.borderedProminent)
                if let observation {
                    Text("Mac au clic · \(observation)   /   \(ClockText.difference(camera: target, mac: observation))").font(.callout)
                }
                Text("Estimation visuelle à la seconde, dépendante du temps de réaction.").font(.caption).foregroundStyle(.secondary)
            } else {
                Text(displayMenu).font(.headline)
                Text(page == 0 ? "Choisissez TC, puis revenez à l’écran de prise de vue. Les trois premiers groupes indiquent les heures, minutes et secondes. Le dernier indique les images." : "Choisissez Durée pour retrouver la longueur de la prise à l’écran. Le timecode continue d’être enregistré dans le rush.")
            }
            Spacer()
            HStack {
                if page > 0 { Button("Précédent") { page -= 1 } }
                Spacer()
                if page + 1 < headings.count { Button("Suivant") { page += 1 }.buttonStyle(.borderedProminent) }
                else { Button("Terminer", action: home).buttonStyle(.borderedProminent) }
            }
        }.multilineTextAlignment(.center).padding(24).frame(width: 620, height: 430)
    }
}
