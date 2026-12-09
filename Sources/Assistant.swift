import SwiftUI
import AppKit
import IOKit
import Sparkle

enum Outcome: Equatable {
    case ready, busy, verified, success(String), cameraNotDetected, failure(String)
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
        if status != 0 && lines.contains("TC_USB_NOT_FOUND") {
            return .cameraNotDetected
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
        VStack(spacing: InterfaceStyle.spacing) {
            ScreenHeader(title: "Synchronisation du timecode", progress: "Étape \(page + 1) sur 3",
                         backTitle: "Accueil", back: home, backDisabled: outcome == .busy || access == .busy)
            HStack(spacing: InterfaceStyle.spacing) {
                StepArrow(symbol: "chevron.left", label: "Étape précédente", visible: page > 0,
                          blocked: outcome == .busy || access == .busy) { move(page - 1) }
                if page == 0 {
                    Image(systemName: "cable.connector")
                        .font(.system(size: 58, weight: .light))
                        .foregroundStyle(InterfaceStyle.accent)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                } else if page == 1 {
                    if access == .cameraNotDetected {
                        VStack(spacing: 10) {
                            Image(systemName: "video.slash")
                                .font(.system(size: 36, weight: .light))
                                .foregroundStyle(InterfaceStyle.muted)
                                .accessibilityHidden(true)
                            Text("La FX30 n’est pas détectée en USB.")
                                .font(InterfaceStyle.heading)
                            usbSettingsButton
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        CameraIllustration(screen: "usb", screenExtension: "pdf")
                    }
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 6) {
                            Text(context.date.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)", locale: .current, timeZone: .current, calendar: .current)))
                                .font(.system(size: 46, weight: .medium, design: .monospaced))
                            Text("Heure locale du Mac").font(InterfaceStyle.caption).foregroundStyle(InterfaceStyle.muted)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                StepArrow(symbol: "chevron.right", label: "Étape suivante", visible: page < 2,
                          blocked: outcome == .busy || access == .busy) { move(page + 1) }
            }
            .padding(.vertical, InterfaceStyle.spacing)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .controlPanel()
            VStack(spacing: 6) {
                Text(page == 1 && access == .cameraNotDetected ? "Reconnecter la FX30" : titles[page]).font(InterfaceStyle.heading)
                switch page {
                case 0:
                    Text("Allumez la caméra et branchez-la au Mac déverrouillé avec un câble USB de données.")
                    Text("Si macOS affiche une demande de connexion, cliquez sur Autoriser.").foregroundStyle(InterfaceStyle.muted)
                case 1:
                    if access != .cameraNotDetected {
                        Text("Sur la FX30, sélectionnez « Pdv à distance » et validez avec la molette.")
                    }
                    switch access {
                    case .busy: ProgressView().controlSize(.small)
                    case .verified:
                        Label("Caméra connectée", systemImage: "checkmark.circle")
                            .foregroundStyle(InterfaceStyle.success)
                    case .cameraNotDetected:
                        usbRecoveryInstructions
                    case let .failure(message):
                        Text(message).foregroundStyle(InterfaceStyle.warning)
                    default:
                        Text("Depuis le menu : Réglage → USB → Mode connex. USB.").foregroundStyle(InterfaceStyle.muted)
                    }
                    if access != .busy {
                        HStack(spacing: InterfaceStyle.spacing) {
                            Button("Vérifier l’accès USB") {
                                access = .busy
                                Task { access = await CameraJob.run(bundle: Bundle.main.bundleURL, checkOnly: true) }
                            }
                            .buttonStyle(ConsoleButtonStyle())
                            if access == .ready {
                                usbSettingsButton
                            }
                        }
                    }
                default:
                    syncPanel
                    Button("Vérifier visuellement le timecode") { showingComparison = true }
                        .buttonStyle(ConsoleButtonStyle())
                        .disabled(outcome == .busy)
                }
            }
            .font(.system(size: 13))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 116)
            .controlPanel()
            .layoutPriority(1)
            ProgressView(value: Double(page + 1), total: 3).frame(width: 68, height: 22)
        }
        .workspaceFrame()
        .sheet(isPresented: $showingComparison) {
            MacTimecodeView(closeTitle: "Retour à la synchronisation") { showingComparison = false }
        }
    }

    private static let hasAccessorySettings: Bool = {
        var arm64: Int32 = 0
        var size = MemoryLayout.size(ofValue: arm64)
        guard sysctlbyname("hw.optional.arm64", &arm64, &size, nil, 0) == 0, arm64 == 1 else { return false }
        let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard battery != IO_OBJECT_NULL else { return false }
        IOObjectRelease(battery)
        return true
    }()

    @State private var showingUSBHelp = false

    private var usbSettingsButton: some View {
        Button(Self.hasAccessorySettings ? "Ouvrir les réglages Accessoires" : "Aide connexion USB") {
            if Self.hasAccessorySettings {
                let pane = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
                let anchor: String
                if #available(macOS 26, *) { anchor = "Accessories" } else { anchor = "Security" }
                if NSWorkspace.shared.open(URL(string: "\(pane)?\(anchor)")!) { return }
            }
            showingUSBHelp = true
        }
        .buttonStyle(ConsoleButtonStyle())
        .alert("Aide connexion USB", isPresented: $showingUSBHelp) {
            Button("Fermer", role: .cancel) {}
        } message: {
            Text("Allumez la FX30, déverrouillez le Mac et rebranchez la caméra avec un câble USB de données. Si une demande apparaît, cliquez sur Autoriser. Sur la FX30, choisissez « Pdv à distance », puis vérifiez de nouveau l’accès USB.")
        }
    }

    private var usbRecoveryInstructions: some View {
        VStack(spacing: 6) {
            if Self.hasAccessorySettings {
                Text("Mac déverrouillé, débranchez puis rebranchez la FX30. Si macOS redemande votre accord, cliquez sur « Autoriser ».")
                if #unavailable(macOS 26) {
                    Text("Dans Confidentialité et sécurité, descendez jusqu’à « Autoriser les accessoires à se connecter ».")
                }
            }
            Text("Utilisez un câble de données, choisissez « Pdv à distance » sur la FX30, puis réessayez.")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder var syncPanel: some View {
        switch outcome {
        case .ready, .verified:
            Text("La vidéo conservera le timecode calé sur l’heure du Mac. Sur la caméra, vous verrez la durée de la prise.")
            Button("Synchroniser le timecode", action: sync).buttonStyle(ConsoleButtonStyle(kind: .primary))
        case .busy:
            ProgressView().controlSize(.small)
            Text("Synchronisation en cours… Gardez la caméra branchée.")
        case let .success(tc):
            Label("Timecode confirmé par la FX30 · " + tc, systemImage: "checkmark.circle.fill")
                .font(InterfaceStyle.heading).foregroundStyle(InterfaceStyle.success)
            Text("Réglages vérifiés · Durée, Preset et Free Run").foregroundStyle(InterfaceStyle.muted)
            Button("Synchroniser la caméra suivante", action: sync).buttonStyle(ConsoleButtonStyle(kind: .primary))
        case .cameraNotDetected:
            Text("FX30 non détectée en USB").foregroundStyle(InterfaceStyle.warning)
            usbRecoveryInstructions
            HStack(spacing: InterfaceStyle.spacing) {
                Button("Réessayer", action: sync).buttonStyle(ConsoleButtonStyle(kind: .primary))
                usbSettingsButton
            }
        case let .failure(message):
            Text("Synchronisation non confirmée").font(InterfaceStyle.heading).foregroundStyle(InterfaceStyle.warning)
            Text(message)
            Button("Réessayer", action: sync).buttonStyle(ConsoleButtonStyle(kind: .primary))
        }
    }
}

@main struct TCSyncApp: App {
    private let updates: SPUStandardUpdaterController? = {
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return nil }
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        if controller.updater.automaticallyChecksForUpdates {
            controller.updater.checkForUpdatesInBackground()
        }
        return controller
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
