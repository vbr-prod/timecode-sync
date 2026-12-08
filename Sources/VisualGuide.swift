import SwiftUI
import AppKit

enum DisplayChoice: String {
    case timecode = "TC"
    case duration = "Durée"
}

struct VisualGuide: View {
    let choice: DisplayChoice
    let close: () -> Void
    @State private var page = 0
    @State private var enlarged = false

    private var steps: [(title: String, instruction: String, image: String?)] {
        [
            ("Appuyer sur MENU", "Le bouton MENU se trouve au-dessus de l’écran, à droite.", nil),
            ("Ouvrir Réglage", "Dans la colonne de gauche, sélectionnez l’onglet jaune avec la mallette.", "setup"),
            ("Sélectionner Option affichage", "Avec la molette, ouvrez le groupe Option affichage.", "display"),
            ("Ouvrir Régl. d’aff. TC/UB", "Sélectionnez cette ligne et appuyez au centre de la molette.", "tcub"),
            ("Choisir " + choice.rawValue, choice == .timecode
                ? "Validez TC, puis revenez en prise de vue pour comparer le compteur à l’horloge du Mac."
                : "Validez Durée, puis revenez en prise de vue pour voir le temps écoulé pendant le rush.",
             choice == .timecode ? "tc" : "duration")
        ]
    }

    var body: some View {
        let step = steps[page]
        VStack(spacing: 10) {
            HStack {
                Text(choice == .timecode ? "Afficher le TC sur la FX30" : "Afficher la durée du rush").font(.headline)
                Spacer()
                Text("Étape \(page + 1) sur \(steps.count)").foregroundStyle(.secondary)
            }
            HStack(spacing: 5) {
                arrow("chevron.left", "Étape précédente", enabled: page > 0) { page -= 1 }
                Group {
                    if enlarged, let name = step.image {
                        TutorialImage(name: name, ext: "png").scaledToFit().padding(4)
                    } else {
                        CameraIllustration(screen: step.image)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                arrow("chevron.right", "Étape suivante", enabled: page + 1 < steps.count) { page += 1 }
            }
            VStack(spacing: 7) {
                Text(step.title).font(.title3.bold())
                Text(step.instruction).multilineTextAlignment(.center)
            }.padding(.horizontal, 16).frame(maxWidth: .infinity).frame(height: 76)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
            HStack {
                if step.image != nil {
                    Button(enlarged ? "Voir le boîtier" : "Agrandir l’écran") { enlarged.toggle() }
                }
                Spacer()
                ProgressView(value: Double(page + 1), total: Double(steps.count)).frame(width: 68)
                Spacer()
                Button(page == steps.count - 1 ? "Terminer" : "Skip", action: close)
            }.frame(height: 28)
        }.padding(20).frame(width: 620, height: 430)
    }

    private func arrow(_ icon: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 24)).frame(width: 34, height: 48)
        }.buttonStyle(.plain).foregroundStyle(Color.accentColor)
            .help(label).accessibilityLabel(label).disabled(!enabled).opacity(enabled ? 1 : 0)
            .accessibilityHidden(!enabled)
    }
}

private struct TutorialImage: View {
    let name: String
    let ext: String
    var body: some View {
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Tutorial"),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().accessibilityHidden(true)
        }
    }
}

private struct CameraIllustration: View {
    let screen: String?
    var body: some View {
        GeometryReader { geo in
            // Coordinates measured on the square, front-on reference photo at 650 px.
            // Center-crop its white margins while keeping the rear controls visible.
            let scale = min(geo.size.width / 650, geo.size.height / 404)
            ZStack(alignment: .topLeading) {
                TutorialImage(name: "FX30", ext: "jpg")
                    .frame(width: 650 * scale, height: 650 * scale)
                    .offset(y: -123 * scale)
                if let screen {
                    TutorialImage(name: screen, ext: "png")
                        .frame(width: 294 * scale, height: 222 * scale)
                        .offset(x: 100 * scale, y: 126 * scale)
                } else {
                    Capsule().strokeBorder(.blue, lineWidth: 3 * scale)
                        .frame(width: 67 * scale, height: 35 * scale)
                        .offset(x: 326 * scale, y: 51 * scale)
                }
            }.frame(width: 650 * scale, height: 404 * scale, alignment: .topLeading).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }
}
