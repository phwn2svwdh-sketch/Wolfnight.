import SwiftUI
import UIKit

struct LobbyView: View {
    @ObservedObject var service: GameService
    @State private var copiedCode = false

    private var roleCounts: [(Role, Int)] {
        let dist = Role.distribution(for: service.state.players.count)
        return Role.allCases.compactMap { role in
            let count = dist.filter { $0 == role }.count
            return count > 0 ? (role, count) : nil
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Button("Leave") {
                        service.leave()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(WolfTheme.textSecondary)

                    Spacer()

                    if service.isHost && service.mode == .online {
                        Button("Close Room") {
                            Task { await service.closeRoom() }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(WolfTheme.crimson)
                    }
                }

                PhaseHeaderView(
                    phase: .lobby,
                    round: 0,
                    subtitle: service.mode == .offline
                        ? "Configure your bot table and start whenever ready."
                        : "Share the room code so friends can join."
                )

                // Room code banner
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ROOM CODE")
                            .font(.caption.weight(.bold))
                            .tracking(1.2)
                            .foregroundColor(WolfTheme.textSecondary)
                        Text(service.state.roomCode)
                            .font(.system(size: 32, weight: .bold, design: .monospaced))
                            .tracking(4)
                    }
                    Spacer()
                    Button {
                        UIPasteboard.general.string = service.state.roomCode
                        copiedCode = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copiedCode = false
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: copiedCode ? "checkmark" : "doc.on.doc")
                            Text(copiedCode ? "Copied" : "Copy")
                        }
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(WolfTheme.surfaceElevated))
                    }
                }
                .wolfCard()

                // Players list
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Players (\(service.state.players.count))")
                            .font(.headline)
                        Spacer()
                        Text(service.canStartGame ? "Ready" : "Need 4+ players")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(service.canStartGame ? WolfTheme.emerald : WolfTheme.amber)
                    }

                    ForEach(service.state.players) { player in
                        HStack(spacing: 12) {
                            PlayerAvatarView(player: player, size: 38, tint: player.isHost ? WolfTheme.amber : WolfTheme.accent)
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
                                Text(player.isBot ? "Bot player" : (player.isHost ? "Host" : "Player"))
                                    .font(.caption)
                                    .foregroundColor(WolfTheme.textTertiary)
                            }
                            Spacer()
                            if player.isHost {
                                Image(systemName: "crown.fill")
                                    .font(.caption)
                                    .foregroundColor(WolfTheme.amber)
                            } else if player.isBot {
                                Image(systemName: "cpu")
                                    .font(.caption)
                                    .foregroundColor(WolfTheme.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .wolfCard()

                // Role distribution preview
                VStack(alignment: .leading, spacing: 10) {
                    Text("Role Setup")
                        .font(.headline)
                    HStack(spacing: 10) {
                        ForEach(roleCounts, id: \.0.id) { role, count in
                            VStack(spacing: 4) {
                                Image(systemName: role.symbolName)
                                    .foregroundColor(WolfTheme.roleColor(role))
                                Text("\(count)")
                                    .font(.headline)
                                Text(role.displayName)
                                    .font(.caption2)
                                    .foregroundColor(WolfTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(WolfTheme.surfaceElevated))
                        }
                    }
                }
                .wolfCard()

                // Host settings
                if service.isHost {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Game Settings")
                            .font(.headline)

                        if service.mode == .offline {
                            Stepper(
                                value: Binding(
                                    get: { service.state.settings.botCount },
                                    set: { newValue in Task { await service.updateBotCount(newValue) } }
                                ),
                                in: 3...9
                            ) {
                                HStack {
                                    Text("Bot Players")
                                    Spacer()
                                    Text("\(service.state.settings.botCount)")
                                        .foregroundColor(WolfTheme.textSecondary)
                                }
                            }
                        }

                        Stepper(
                            value: Binding(
                                get: { service.state.settings.discussionSeconds },
                                set: { newValue in Task { await service.updateDiscussionSeconds(newValue) } }
                            ),
                            in: 30...300,
                            step: 15
                        ) {
                            HStack {
                                Text("Discussion Timer")
                                Spacer()
                                Text("\(service.state.settings.discussionSeconds)s")
                                    .foregroundColor(WolfTheme.textSecondary)
                            }
                        }

                        Toggle(
                            isOn: Binding(
                                get: { service.state.settings.revealEliminatedRole },
                                set: { newValue in Task { await service.updateRevealRole(newValue) } }
                            )
                        ) {
                            Text("Reveal role on elimination")
                        }
                        .tint(WolfTheme.accent)
                    }
                    .wolfCard()

                    Button {
                        Task { await service.startGame() }
                    } label: {
                        Text("Start Game")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!service.canStartGame)
                    .opacity(service.canStartGame ? 1.0 : 0.5)
                } else {
                    Text("Waiting for the host to start the game…")
                        .font(.subheadline)
                        .foregroundColor(WolfTheme.textSecondary)
                        .padding(.top, 8)
                }
            }
            .padding(20)
        }
        .screen()
    }
}
