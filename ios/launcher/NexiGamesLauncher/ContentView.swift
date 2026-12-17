import SwiftUI
import UIKit

// MARK: - Condivisione: da qui l'IPA passa ad AltStore / Sideloadly / AirDrop sul Mac

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    var onComplete: (() -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in onComplete?() }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - UI

struct ContentView: View {
    @EnvironmentObject var store: ReleaseStore
    @State private var showShare = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.043, green: 0.063, blue: 0.125),
                                    Color(red: 0.075, green: 0.094, blue: 0.18)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    header
                    statusCard
                    if let rel = store.release { releaseCard(rel) }
                    actions
                    howtoCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 34)
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: store.shareItems) {
                store.confirmInstall = true
            }
            .ignoresSafeArea()
        }
        .alert("Gioco installato?", isPresented: $store.confirmInstall) {
            Button("Sì, aggiorna") { store.confermaInstallazione() }
            Button("Ancora no", role: .cancel) {}
        } message: {
            Text("Quando l'app è installata sul tuo iPhone, tocca “Sì, aggiorna” per registrare la nuova versione.")
        }
    }

    // MARK: testata

    private var header: some View {
        VStack(spacing: 10) {
            if let logo = UIImage(named: "Logo") {
                Image(uiImage: logo)
                    .resizable()
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
            }
            Text("NexiGames Launcher")
                .font(.system(size: 27, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
            Text("Versione launcher \(store.versioneLauncher) · iOS")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.55))
        }
        .padding(.top, 6)
    }

    // MARK: stato

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch store.phase {
            case .idle:
                row(icon: "circle.dashed", testo: "Premi “Controlla aggiornamenti”.", colore: .white.opacity(0.7))
            case .checking:
                row(icon: "arrow.triangle.2.circlepath", testo: "Controllo in corso…", colore: .cyan,
                    spinner: true)
            case .ready:
                if let rel = store.release {
                    if store.iosGameIPA == nil {
                        row(icon: "exclamationmark.triangle.fill",
                            testo: "Questa release non contiene ancora il pacchetto iOS.",
                            colore: .orange)
                    } else if store.aggiornamentoDisponibile {
                        row(icon: "arrow.down.circle.fill",
                            testo: "Aggiornamento disponibile: \(rel.version)",
                            colore: .green)
                    } else if store.installedVersion == rel.version {
                        row(icon: "checkmark.circle.fill",
                            testo: "Hai già l'ultima versione (\(rel.version)).",
                            colore: .green)
                    } else {
                        row(icon: "checkmark.circle.fill",
                            testo: "Versione \(rel.version) pronta da scaricare.",
                            colore: .green)
                    }
                }
            case .downloading(let pct):
                VStack(alignment: .leading, spacing: 8) {
                    row(icon: "arrow.down.circle", testo: "Scaricamento… \(Int(pct * 100))%",
                        colore: .cyan, spinner: true)
                    ProgressView(value: pct)
                        .tint(.green)
                }
            case .downloaded:
                row(icon: "checkmark.circle.fill", testo: "Aggiornamento scaricato: installalo qui sotto.",
                    colore: .green)
            case .failed(let msg):
                row(icon: "xmark.circle.fill", testo: msg, colore: .red)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private func row(icon: String, testo: String, colore: Color, spinner: Bool = false) -> some View {
        HStack(spacing: 10) {
            if spinner {
                ProgressView().tint(colore)
            } else {
                Image(systemName: icon).foregroundColor(colore).font(.system(size: 18, weight: .semibold))
            }
            Text(testo)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: release

    private func releaseCard(_ rel: GitHubRelease) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Ultima versione \(rel.version)")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                if let ipa = store.iosGameIPA {
                    Text(byteString(ipa.size))
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            if let name = rel.name, !name.isEmpty {
                Text(name)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.75))
            }
            Text(store.notaRelease)
                .font(.footnote)
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(12)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: azioni

    private var actions: some View {
        VStack(spacing: 12) {
            Button {
                Task { await store.check() }
            } label: {
                label("Controlla aggiornamenti", icon: "arrow.triangle.2.circlepath", color: .white.opacity(0.14))
            }
            .disabled(store.phase == .checking)

            if store.iosGameIPA != nil {
                if store.serveDownload {
                    Button {
                        Task { await store.download() }
                    } label: {
                        label("Scarica aggiornamento", icon: "arrow.down.circle.fill", color: .green, dark: true)
                    }
                    .disabled(store.phase == .checking || isDownloading)
                } else if let url = store.downloadedIPA {
                    Button {
                        store.installShare()
                        showShare = true
                    } label: {
                        label("Installa l'app (\(url.lastPathComponent))", icon: "square.and.arrow.down.fill",
                              color: .green, dark: true)
                    }
                }
            }

            Button { store.openReleasePage() } label: {
                label("Apri la pagina delle release", icon: "safari.fill", color: .white.opacity(0.14))
            }
        }
    }

    private var isDownloading: Bool {
        if case .downloading = store.phase { return true }
        return false
    }

    private func label(_ testo: String, icon: String, color: Color, dark: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(testo)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .font(.subheadline.weight(.bold))
        .foregroundColor(dark ? Color(red: 0.05, green: 0.1, blue: 0.05) : .white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: istruzioni

    private var howtoCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Come si installa")
                .font(.headline)
                .foregroundColor(.white)
            Text("1. Scarica l'aggiornamento qui sopra.\n" +
                 "2. Toca “Installa l'app” e scegli AltStore / Sideloadly sul tuo iPhone, oppure trasferisci l'IPA sul Mac con AirDrop.\n" +
                 "3. Sul Mac apri l'IPA con AltStore o Sideloadly: firmato con il tuo Apple ID, senza account sviluppatore.\n" +
                 "4. Quando i colleghi pubblicano una nuova release su GitHub, qui compare subito “Scarica aggiornamento”.")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
            Text("Il gioco si installa separatamente dal launcher: il launcher serve solo a tenerlo aggiornato.")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.4))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.white.opacity(0.07))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
    }

    private func byteString(_ n: Int64) -> String {
        var v = Double(n)
        let uniti = ["B", "KB", "MB", "GB"]
        var i = 0
        while v >= 1024 && i < uniti.count - 1 { v /= 1024; i += 1 }
        return i == 0 ? "\(Int(v)) \(uniti[i])" : String(format: "%.1f %@", v, uniti[i])
    }
}
