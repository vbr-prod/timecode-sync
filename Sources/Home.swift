import SwiftUI

private enum Screen { case home, sync, verify, freeRun }

struct HomeView: View {
    @State private var screen = Screen.home
    var body: some View {
        switch screen {
        case .home:
            VStack(alignment: .leading, spacing: 12) {
                Text("TC Sync").font(.largeTitle.bold())
                row("Sync TC", "Régler la FX30 à l’heure du Mac", "arrow.triangle.2.circlepath", .sync)
                Divider()
                row("Afficher le TC sur la caméra", "Retrouver le réglage d’affichage de la FX30", "camera.viewfinder", .verify)
                row("Activer Free Run", "Régler le compteur pour qu’il avance entre les prises", "timer", .freeRun)
            }.padding(30).frame(width: 620, height: 430)
        case .sync: Wizard { screen = .home }
        case .verify:
            VStack(spacing: 18) {
                Text("Afficher le TC sur la FX30").font(.title.bold())
                Text("MENU → Réglage → Option affichage → Régl. d’aff. TC/UB → TC").font(.headline)
                Text("Revenez à l’écran de prise de vue. Pour retrouver la durée de la prise, choisissez Durée dans le même menu.")
                Button("Accueil") { screen = .home }
            }.multilineTextAlignment(.center).padding(24).frame(width: 620, height: 430)
        case .freeRun: Guide { screen = .home }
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

private struct Guide: View {
    let home: () -> Void
    @State private var page = 0

    var body: some View {
        let headings = ["Ouvrir TC/UB", "Choisir Preset", "Activer Free Run", "Vérifier le compteur"]
        VStack(spacing: 16) {
            HStack {
                Button("Accueil", action: home)
                Spacer()
                Text("Étape \(page + 1) sur \(headings.count)").foregroundStyle(.secondary)
            }
            Text(headings[page]).font(.title.bold())
            Text(["Sur la FX30 en mode film, ouvrez MENU → Prise de vue → TC/UB.",
                      "Ouvrez Time Code Make et choisissez Preset pour utiliser la valeur donnée par TC Sync.",
                      "Revenez à TC/UB, ouvrez Time Code Run et choisissez Free Run.",
                      "Choisissez TC dans Régl. d’aff. TC/UB. Revenez en prise de vue et observez le compteur avancer même hors REC. Remettez ensuite l’affichage sur Durée."][page])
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
