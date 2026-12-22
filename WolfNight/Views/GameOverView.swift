import SwiftUI

struct GameOverView: View {
    @ObservedObject var service: GameService
    let onExit: () -> Void

    private var winner: GameWinner {
        service.state.winner ?? .village
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill((winner == .village ? WolfTheme.emerald : WolfTheme.crimson).opacity(0.20))
                            .frame(width: 98, height: 98)
                        Image(systemName: winner.symbolName)
                            .font(.system(size: 46))
                            .foregroundColor(winner == .village ? WolfTheme.emerald : WolfTheme.crimson)
                    }

                    Text(winner.title)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)

                    Text(winner.subtitle)
                        .font(.subheadline)
                        .foregroundColor(WolfTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 12)

                // Full role reveal
                VStack(alignment: .leading, spacing: 12) {
                    Text("Final Roles")
                        .font(.headline)

                    ForEach(service.state.players) { player in
                        HStack(spacing: 12) {
                            PlayerAvatarView(
                                player: player,
                                size: 38,
                                tint: WolfTheme.roleColor(player.role)
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(player.name)
                                        .font(.subheadline.weight(.semibold))
                                    if player.id == service.playerId {
                                        Text("(You)")
                                            .font(.caption)
                                            .foregroundColor(WolfTheme.textSecondary)
                                    }
                                }
                                Text(player.isAlive ? "Survived" : "Eliminated")
                                    .font(.caption)
                                    .foregroundColor(player.isAlive ? WolfTheme.emerald : WolfTheme.textTertiary)
                            }
                            Spacer()
                            if let role = player.role {
                                HStack(spacing: 4) {
                                    Image(systemName: role.symbolName)
                                    Text(role.displayName)
                                }
                                .font(.caption.weight(.bold))
                                .foregroundColor(WolfTheme.roleColor(role))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(WolfTheme.roleColor(role).opacity(0.16)))
                            }
                        }
                    }
                }
                .wolfCard()

                // Recap log
                if !service.state.logs.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Game Recap")
                            .font(.headline)
                        ForEach(service.state.logs) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Text("R\(entry.round)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(WolfTheme.accent)
                                    .frame(width: 24, alignment: .leading)
                                Text(entry.text)
                                    .font(.caption)
                                    .foregroundColor(WolfTheme.textSecondary)
                            }
                        }
                    }
                    .wolfCard()
                }

                VStack(spacing: 10) {
                    if service.isHost {
                        Button {
                            Task { await service.playAgain() }
                        } label: {
                            Text("Play Again")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }

                    Button {
                        onExit()
                    } label: {
                        Text("Back to Home")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(20)
        }
        .screen()
    }
}
