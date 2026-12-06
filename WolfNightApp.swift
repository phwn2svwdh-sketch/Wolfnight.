import SwiftUI

@main
struct WolfNightApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

/// Owns the active GameService. Chooses Firebase when Config.plist has real keys,
/// otherwise the in-memory offline practice store (with bots).
struct RootView: View {
    @State private var service: GameService?

    var body: some View {
        Group {
            if let service = service {
                ContentView(service: service, onExit: { self.service = nil })
            } else {
                HomeView(hasBackend: AppConfig.hasBackend) { offline in
                    if !offline, let store = AppConfig.makeOnlineStore() {
                        service = GameService(store: store, mode: .online)
                    } else {
                        service = GameService(store: LocalStore(), mode: .offline)
                    }
                }
            }
        }
    }
}
