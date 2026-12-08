import SwiftUI
import AppKit
import Sparkle

enum Outcome: Equatable {
    case ready, busy, verified, success(String), failure(String)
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

    static func run(bundle: URL, checkOnly: Bool = false) async -> Outcome {
        await Task.detached {
            let process = Process()
            process.executableURL = bundle.appendingPathComponent("Contents/MacOS/tc-camera")
            process.arguments = [checkOnly ? "--check-access" : "--sync"]
            process.currentDirectoryURL = bundle
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            do { try process.run() }
            catch { return .failure("Le module caméra est indisponible. Réinstallez Timecode Sync.") }
            let timeout = DispatchWorkItem {
                if process.isRunning { process.terminate() }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 55, execute: timeout)
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            timeout.cancel()
            let output = String(decoding: data, as: UTF8.self)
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
    @State private var showingComparison = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    let titles = ["Brancher la FX30 au Mac", "Choisir le mode USB", "Synchroniser le timecode"]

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
        VStack(spacing: 10) {
            HStack {
                Button("Accueil", action: home).disabled(outcome == .busy || access == .busy)
                Text("Synchronisation du timecode").font(.headline)
                Spacer()
                Text("Étape \(page + 1) sur 3").foregroundStyle(.secondary)
            }
            HStack(spacing: 5) {
                arrow("chevron.left", "Étape précédente", visible: page > 0) { move(page - 1) }
                if page == 0 {
                    Image(systemName: "cable.connector").font(.system(size: 60, weight: .light))
                        .foregroundStyle(Color.accentColor).frame(maxWidth: .infinity).accessibilityHidden(true)
                } else if page == 1 {
                    CameraIllustration(screen: "usb", screenExtension: "pdf")
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 6) {
                            Text(context.date.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)", locale: .current, timeZone: .current, calendar: .current)))
                                .font(.system(size: 46, weight: .medium, design: .monospaced))
                            Text("Heure locale du Mac").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                arrow("chevron.right", "Étape suivante", visible: page < 2) { move(page + 1) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 7) {
                Text(titles[page]).font(.title3.bold())
                switch page {
                case 0:
                    Text("Allumez la caméra et branchez-la au Mac déverrouillé avec un câble USB de données.")
                    Text("Si macOS affiche une demande de connexion, cliquez sur Autoriser.").foregroundStyle(.secondary)
                case 1:
                    Text("Sur la FX30, sélectionnez « Pdv à distance » et validez avec la molette.")
                    switch access {
                    case .busy: ProgressView().controlSize(.small)
                    case .verified: Label("Caméra connectée", systemImage: "checkmark.circle")
                    case let .failure(message): Text(message).font(.callout)
                    default: Text("Depuis le menu : Réglage → USB → Mode connex. USB.").foregroundStyle(.secondary)
                    }
                    if access != .busy {
                        Button("Vérifier l’accès USB") {
                            access = .busy
                            Task { access = await CameraJob.run(bundle: Bundle.main.bundleURL, checkOnly: true) }
                        }
                    }
                default:
                    syncPanel
                    Button("Vérifier visuellement le timecode") { showingComparison = true }
                        .disabled(outcome == .busy)
                }
            }.multilineTextAlignment(.center).padding(.horizontal, 22)
                .frame(maxWidth: .infinity).frame(minHeight: 116)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 13))
            ProgressView(value: Double(page + 1), total: 3).frame(width: 68, height: 28)
        }.padding(20).frame(width: 620, height: 430)
        .sheet(isPresented: $showingComparison) {
            MacTimecodeView(closeTitle: "Retour à la synchronisation") { showingComparison = false }
        }
    }

    func arrow(_ icon: String, _ label: String, visible: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 22, weight: .medium)).frame(width: 64).frame(maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(Color.accentColor).accessibilityLabel(label)
            .help(label).disabled(!visible || outcome == .busy || access == .busy).opacity(visible ? 1 : 0)
            .accessibilityHidden(!visible)
    }

    @ViewBuilder var syncPanel: some View {
        switch outcome {
        case .ready, .verified:
            Text("La vidéo conservera le timecode calé sur l’heure du Mac. Sur la caméra, vous verrez la durée de la prise.")
            Button("Synchroniser le timecode", action: sync).buttonStyle(.borderedProminent).controlSize(.large)
        case .busy:
            ProgressView().controlSize(.small)
            Text("Synchronisation en cours… Gardez la caméra branchée.")
        case let .success(tc):
            Label("Timecode confirmé par la FX30 · " + tc, systemImage: "checkmark.circle.fill").font(.headline)
            Text("Réglages vérifiés · Durée, Preset et Free Run").foregroundStyle(.secondary)
            Button("Synchroniser la caméra suivante", action: sync).buttonStyle(.borderedProminent)
        case let .failure(message):
            Text("Synchronisation non confirmée").font(.headline)
            Text(message)
            Button("Réessayer", action: sync).buttonStyle(.borderedProminent)
        }
    }
}

@main struct TCSyncApp: App {
    private let updates: SPUStandardUpdaterController? = {
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return nil }
        return SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }()

    var body: some Scene {
        WindowGroup("Timecode Sync") { HomeView() }
            .windowResizability(.contentSize)
            .commands {
                CommandGroup(replacing: .newItem) {}
                CommandGroup(after: .appInfo) {
                    Button("Rechercher une mise à jour…") {
                        if let updates {
                            updates.checkForUpdates(nil)
                        } else {
                            let alert = NSAlert()
                            alert.messageText = "Version locale"
                            alert.informativeText = "Lorsque la première version publique sera disponible sur GitHub, installez-la une fois. Vous pourrez ensuite télécharger les mises à jour depuis ce menu."
                            alert.runModal()
                        }
                    }
                }
            }
    }
}
