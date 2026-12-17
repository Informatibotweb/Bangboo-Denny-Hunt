import SwiftUI

@main
struct NexibotApp: App {
    @StateObject private var host = GameHost()

    var body: some Scene {
        WindowGroup {
            GameScreen()
                .environmentObject(host)
                .background(Color.black.ignoresSafeArea())
                .preferredColorScheme(.dark)
        }
    }
}
