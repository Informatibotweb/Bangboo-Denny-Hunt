import SwiftUI

@main
struct NexibotApp: App {
    @StateObject private var host = GameHost()

    var body: some Scene {
        WindowGroup {
            GameScreen()
                .environmentObject(host)
                .background(Color.black.ignoresSafeArea())
                .persistentColorSchemeDark()
        }
    }
}

private extension View {
    @ViewBuilder
    func persistentColorSchemeDark() -> some View {
        if #available(iOS 15.0, *) {
            self.preferredColorScheme(.dark)
        } else {
            self
        }
    }
}
