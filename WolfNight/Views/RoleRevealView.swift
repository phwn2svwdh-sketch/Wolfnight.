import SwiftUI

struct RoleRevealView: View {
    @ObservedObject var service: GameService
    @State private var isRevealed = false

    private var role: Role {
        service.myRole ?? .villager
    }

    var body: some View {
        VStack(spacing: 24) {
            PhaseHeaderView(
                phase: .roleReveal,
                round: service.state.round,
                subtitle: "Keep your screen hidden from others."
            )

            Spacer()

            Button {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                    isRevealed.toggle()
                }
            } label: {
                VStack(spacing: 18) {
                    if isRevealed {
                        Image(systemName: role.symbolName)
                            .font(.system(size: 56))
                            .foregroundColor(WolfTheme.roleColor(role))

                        Text(role.displayName)
                            .font(.system(size: 32, weight: .bold, design: .rounded))

                        Text(role.shortDescription)
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)

                        if role == .werewolf {
                            let teammates = service.werewolfTeammates
                            if !teammates.isEmpty {
                                VStack(spacing: 4) {
                                    Text("PACK MEMBERS")
                                        .font(.caption2.weight(.bold))
                                        .tracking(1.1)
                                        .foregroundColor(WolfTheme.crimson)
                                    Text(teammates.map(\.name).joined(separator: ", "))
                                        .font(.subheadline.weight(.semibold))
                                }
                                .padding(.top, 4)
                            }
                        }

                        Text("Tap to hide")
                            .font(.caption)
                            .foregroundColor(WolfTheme.textTertiary)
                    } else {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 52))
                            .foregroundColor(WolfTheme.accent)

                        Text("Tap to Reveal Your Role")
                            .font(.title3.weight(.semibold))

                        Text("Make sure nobody else is peeking.")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 280)
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(isRevealed ? WolfTheme.roleColor(role).opacity(0.14) : WolfTheme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(isRevealed ? WolfTheme.roleColor(role).opacity(0.55) : WolfTheme.stroke, lineWidth: 1.5)
                )
            }
            .buttonStyle(.plain)

            Spacer()

            VStack(spacing: 12) {
                Button {
                    Task { await service.markReady() }
                } label: {
                    Text(service.isReady ? "Waiting for others…" : "I Understand My Role")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(service.isReady)

                if service.isHost && service.mode == .online && !service.isReady {
                    Button {
                        Task { await service.advanceFromRoleReveal() }
                    } label: {
                        Text("Begin Night (Host Override)")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                } else {
                    Text("\(service.state.readyIds.count) / \(service.expectedReadyCount) ready")
                        .font(.caption)
                        .foregroundColor(WolfTheme.textSecondary)
                }
            }
        }
        .padding(20)
        .screen()
    }
}
