import SwiftUI
import AppKit

enum Outcome: Equatable {
    case ready, busy, verified, measured(String, String), success(String), failure(String)
}

enum CameraJob {
    static func decode(status: Int32, output: String) -> Outcome {
        let lines = output.components(separatedBy: .newlines)
        if status == 0, let line = lines.last(where: { $0.hasPrefix("TC_OK ") }) {
            let time = String(line.dropFirst(6))
            if time.range(of: #"^(?:[01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]:00$"#, options: .regularExpression) != nil {
                return .success(time)
            }
        }
        let message = lines.last(where: { $0.hasPrefix("TC_ERROR ") }).map { String($0.dropFirst(9)) }
        return .failure(message ?? "Impossible de confirmer le timecode. Rebranchez la caméra et réessayez.")
    }

    static func run(bundle: URL, checkOnly: Bool = false, reading: Bool = false) async -> Outcome {
        await Task.detached {
            let process = Process()
            process.executableURL = bundle.appendingPathComponent("Contents/MacOS/tc-camera")
            process.arguments = [reading ? "--read-tc" : (checkOnly ? "--check-access" : "--sync")]
            process.currentDirectoryURL = bundle
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            do { try process.run() }
            catch { return .failure("Le module caméra est indisponible. Réinstallez TC Sync.") }
            let timeout = DispatchWorkItem {
                if process.isRunning { process.terminate() }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 55, execute: timeout)
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            timeout.cancel()
            let output = String(decoding: data, as: UTF8.self)
            if reading, process.terminationStatus == 0,
               let line = output.split(whereSeparator: \.isNewline).last(where: { $0.hasPrefix("TC_READ ") }) {
                let fields = line.split(separator: " ").map(String.init)
                if fields.count == 3, fields[1].count == 11,
                   ClockText.seconds(String(fields[1].prefix(8))) != nil, ClockText.seconds(fields[2]) != nil {
                    return .measured(fields[1], fields[2])
                }
            }
            if checkOnly && process.terminationStatus == 0 && output.split(whereSeparator: \.isNewline).contains("TC_ACCESS_OK") {
                return .verified
            }
            return decode(status: process.terminationStatus, output: output)
        }.value
    }
}

struct Wizard: View {
    let home: () -> Void
    @State private var page = 0
    @State private var outcome = Outcome.ready
    @State private var access = Outcome.ready
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    let titles = ["Préparer le timecode", "Autoriser la connexion USB", "Synchroniser le TC"]

    func move(_ next: Int) {
        guard outcome != .busy && access != .busy else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { page = next }
    }

    func sync() {
        guard outcome != .busy && access != .busy else { return }
        outcome = .busy
        Task { outcome = await CameraJob.run(bundle: Bundle.main.bundleURL) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack { Button("Accueil", action: home).disabled(outcome == .busy || access == .busy); Spacer() }.padding(.top, 12)
            Text("Étape \(page + 1) sur 3").font(.title3.weight(.light)).foregroundStyle(.secondary)
                .padding(.top, 21)
            HStack {
                arrow("chevron.left", "Étape précédente", visible: page > 0) { move(page - 1) }
                Spacer()
                VStack(spacing: 18) {
                    if page == 2 {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            VStack(spacing: 6) {
                                Text(context.date.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)", locale: .current, timeZone: .current, calendar: .current)))
                                    .font(.system(size: 49, weight: .light, design: .monospaced))
                                Text("Heure locale du Mac").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Image(systemName: page == 0 ? "timer" : "cable.connector")
                            .font(.system(size: 55, weight: .light)).foregroundStyle(Color.accentColor)
                            .accessibilityHidden(true)
                    }
                    Text(titles[page]).font(.system(size: 25, weight: .semibold))
                }
                Spacer()
                arrow("chevron.right", "Étape suivante", visible: page < 2) { move(page + 1) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 12) {
                switch page {
                case 0:
                    Text("Configuration automatique de la FX30").font(.headline)
                    Text("L’écran affiche la durée de la prise. Le rush conserve le timecode calé sur l’heure du Mac.")
                    Text("Le bouton de synchro applique Durée, Preset et Free Run.").foregroundStyle(.secondary)
                case 1:
                    Text("Branchez la FX30 en Pdv à distance sur le Mac déverrouillé.")
                    switch access {
                    case .busy: ProgressView().controlSize(.small)
                    case .verified: Label("Connexion USB vérifiée en lecture seule", systemImage: "checkmark.circle")
                    case let .failure(message): Text(message).font(.callout)
                    default: Text("Si macOS demande d’autoriser l’accessoire USB, cliquez sur Autoriser.").foregroundStyle(.secondary)
                    }
                    if access != .busy {
                        Button("Vérifier l’accès USB") {
                            access = .busy
                            Task { access = await CameraJob.run(bundle: Bundle.main.bundleURL, checkOnly: true) }
                        }
                    }
                default: syncPanel
                }
            }.multilineTextAlignment(.center).padding(.horizontal, 22)
                .frame(maxWidth: .infinity).frame(height: 164)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
            ZStack {
                HStack(spacing: 4) {
                    ForEach(0..<3) { index in
                        Capsule().fill(index <= page ? Color.accentColor : Color.secondary.opacity(0.20))
                            .frame(width: 23, height: 4)
                    }
                }.accessibilityHidden(true)
                HStack {
                    Spacer()
                    if page < 2 {
                        Button { move(2) } label: { Label("Skip", systemImage: "forward.end") }
                            .help("Aller directement à la synchronisation").disabled(access == .busy)
                    } else {
                        Button("Revoir les étapes") { outcome = .ready; move(0) }.disabled(outcome == .busy)
                    }
                }
            }.frame(height: 62)
        }.padding(.horizontal, 24).frame(width: 620, height: 430)
    }

    func arrow(_ icon: String, _ label: String, visible: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 22, weight: .medium)).frame(width: 38, height: 48)
        }.buttonStyle(.plain).foregroundStyle(Color.accentColor).accessibilityLabel(label)
            .help(label).disabled(!visible || outcome == .busy || access == .busy).opacity(visible ? 1 : 0)
            .accessibilityHidden(!visible)
    }

    @ViewBuilder var syncPanel: some View {
        switch outcome {
        case .ready, .verified, .measured:
            Text("Le Mac vérifie l’accès USB avant de régler le TC. Acceptez la demande de connexion si macOS l’affiche.")
            Button("Synchroniser le TC", action: sync).buttonStyle(.borderedProminent).controlSize(.large)
        case .busy:
            ProgressView().controlSize(.small)
            Text("Synchronisation en cours… Gardez la caméra branchée.")
        case let .success(tc):
            Label("TC écrit et relu · " + tc, systemImage: "checkmark.circle.fill").font(.headline)
            Text("Réglages vérifiés · Durée, Preset et Free Run").foregroundStyle(.secondary)
            Button("Synchroniser la caméra suivante", action: sync).buttonStyle(.borderedProminent)
        case let .failure(message):
            Text("Synchro non confirmée").font(.headline)
            Text(message)
            Button("Réessayer", action: sync).buttonStyle(.borderedProminent)
        }
    }
}

@main struct TCSyncApp: App {
    var body: some Scene {
        WindowGroup("TC Sync") { HomeView() }
            .windowResizability(.contentSize)
            .commands {
                CommandGroup(replacing: .newItem) {}
                if let path = Bundle.main.object(forInfoDictionaryKey: "TCReleasesURL") as? String,
                   let url = URL(string: path), url.scheme == "https" {
                    CommandGroup(after: .appInfo) {
                        Button("Télécharger la dernière version…") { NSWorkspace.shared.open(url) }
                    }
                }
            }
    }
}
