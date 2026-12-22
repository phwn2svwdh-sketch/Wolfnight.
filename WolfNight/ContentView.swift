import SwiftUI

/// Routes the synced public phase (plus this device's private info) to the right screen.
struct ContentView: View {
    @ObservedObject var service: GameService
    let onExit: () -> Void

    var body: some View {
        Group {
            if service.roomClosed && service.state.phase == .lobby {
                closedView
            } else if !service.inRoom {
                LobbyEntryView(service: service, onBack: onExit)
            } else {
                switch service.state.phase {
                case .lobby:       LobbyView(service: service)
                case .roleReveal:  RoleRevealView(service: service)
                case .night:       NightView(service: service)
                case .morning:     MorningView(service: service)
                case .discussion:  DiscussionView(service: service)
                case .vote:        VoteView(service: service)
                case .voteResult:  VoteResultView(service: service)
                case .gameOver:    GameOverView(service: service, onExit: {
                    service.leave()
                    onExit()
                })
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: service.state.phase)
    }

    private var closedView: some View {
        VStack(spacing: 16) {
            Text("The host closed this room.").font(.title3)
            Button("Back") { service.leave(); onExit() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(30)
        .screen()
    }
}
