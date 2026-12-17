import SwiftUI

// MARK: - Ospite del gioco: avvia il server locale e espone l'URL di partenza

@MainActor
final class GameHost: ObservableObject {
    @Published var baseURL: URL?
    @Published var errorMessage: String?

    private var server: LocalServer?

    func start() {
        guard baseURL == nil, server == nil else { return }
        guard let webRoot = Bundle.main.url(forResource: "web", withExtension: nil) else {
            errorMessage = "Contenuti del gioco mancanti: reinstalla l'app."
            return
        }
        let srv = LocalServer(root: webRoot)
        do {
            let url = try srv.start()
            server = srv
            baseURL = url
        } catch {
            errorMessage = "Impossibile avviare il gioco: \(error.localizedDescription)"
        }
    }
}

// MARK: - Schermata

struct GameScreen: View {
    @EnvironmentObject private var host: GameHost

    var body: some View {
        ZStack {
            Color(red: 0.043, green: 0.063, blue: 0.125).ignoresSafeArea()

            if let error = host.errorMessage {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 44))
                        .foregroundColor(.orange)
                    Text(error)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            } else if let url = host.baseURL {
                GameWebView(url: url)
                    .ignoresSafeArea()
            } else {
                ProgressView("Avvio del gioco…")
                    .progressViewStyle(.circular)
                    .tint(.green)
                    .foregroundColor(.white)
            }
        }
        .onAppear { host.start() }
        .statusBarHidden(true)
        .persistentSystemOverlaysHidden()
    }
}

private extension View {
    /// Nasconde la barra home su iOS 16+ (rimane neutro su iOS 15).
    @ViewBuilder
    func persistentSystemOverlaysHidden() -> some View {
        if #available(iOS 16.0, *) {
            self.persistentSystemOverlays(.hidden)
        } else {
            self
        }
    }
}
