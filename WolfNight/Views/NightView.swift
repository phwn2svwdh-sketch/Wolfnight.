import SwiftUI

struct NightView: View {
    @ObservedObject var service: GameService
    @State private var selectedTargetId: String?

    private var currentSeerResult: SeerResult? {
        service.mySeerResults.first { $0.round == service.state.round }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                PhaseHeaderView(
                    phase: .night,
                    round: service.state.round,
                    subtitle: service.isAlive
                        ? (service.myRole?.nightPrompt ?? "The village sleeps.")
                        : "You have been eliminated. Watch quietly as the night unfolds."
                )

                if let role = service.myRole, service.isAlive {
                    HStack(spacing: 10) {
                        Image(systemName: role.symbolName)
                            .foregroundColor(WolfTheme.roleColor(role))
                        Text("Your role: \(role.displayName)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                    .wolfCard()
                }

                if service.isAlive, let role = service.myRole, role != .villager {
                    if let result = currentSeerResult, role == .seer {
                        VStack(spacing: 12) {
                            Image(systemName: result.isWerewolf ? "exclamationmark.shield.fill" : "checkmark.shield.fill")
                                .font(.system(size: 46))
                                .foregroundColor(result.isWerewolf ? WolfTheme.crimson : WolfTheme.emerald)
                            Text(result.targetName)
                                .font(.title2.weight(.bold))
                            Text(result.isWerewolf ? "IS A WEREWOLF!" : "is NOT a werewolf.")
                                .font(.headline)
                                .foregroundColor(result.isWerewolf ? WolfTheme.crimson : WolfTheme.emerald)
                        }
                        .frame(maxWidth: .infinity)
                        .wolfCard()

                        if service.isHost {
                            Button {
                                Task { await service.resolveNight() }
                            } label: {
                                Text("Continue to Dawn")
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        } else {
                            Text("Waiting for dawn…")
                                .font(.subheadline)
                                .foregroundColor(WolfTheme.textSecondary)
                        }
                    } else if let lockedId = service.myNightTargetId,
                              let target = service.state.player(withId: lockedId) {
                        VStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 40))
                                .foregroundColor(WolfTheme.emerald)
                            Text("Action locked in")
                                .font(.headline)
                            Text("Target: \(target.name)")
                                .font(.subheadline)
                                .foregroundColor(WolfTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .wolfCard()

                        if service.isHost {
                            Button {
                                Task { await service.resolveNight() }
                            } label: {
                                Text("Resolve Night")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Select a player")
                                .font(.headline)

                            ForEach(service.eligibleNightTargets) { target in
                                let isSelected = selectedTargetId == target.id
                                Button {
                                    selectedTargetId = target.id
                                } label: {
                                    HStack(spacing: 12) {
                                        PlayerAvatarView(
                                            player: target,
                                            size: 40,
                                            tint: isSelected ? WolfTheme.roleColor(role) : WolfTheme.accent
                                        )
                                        Text(target.name)
                                            .font(.subheadline.weight(.semibold))
                                        if target.id == service.playerId {
                                            Text("(You)")
                                                .font(.caption)
                                                .foregroundColor(WolfTheme.textSecondary)
                                        }
                                        Spacer()
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(isSelected ? WolfTheme.roleColor(role) : WolfTheme.textTertiary)
                                    }
                                    .padding(12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14)
                                            .fill(isSelected ? WolfTheme.roleColor(role).opacity(0.18) : WolfTheme.surfaceElevated)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(isSelected ? WolfTheme.roleColor(role).opacity(0.6) : Color.clear, lineWidth: 1.5)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .wolfCard()

                        Button {
                            guard let targetId = selectedTargetId else { return }
                            Task { await service.submitNightAction(targetId: targetId) }
                        } label: {
                            Text(nightActionLabel(for: role))
                        }
                        .buttonStyle(PrimaryButtonStyle(tint: WolfTheme.roleColor(role)))
                        .disabled(selectedTargetId == nil)
                        .opacity(selectedTargetId == nil ? 0.55 : 1.0)
                    }
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "zzz")
                            .font(.system(size: 44))
                            .foregroundColor(WolfTheme.moon.opacity(0.8))
                        Text("The night is quiet…")
                            .font(.headline)
                        Text("Special roles are making their moves in the dark.")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                    .wolfCard()

                    if service.isHost {
                        Button {
                            Task { await service.resolveNight() }
                        } label: {
                            Text("Skip to Dawn")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                }

                if service.myRole == .seer && !service.mySeerResults.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Past Visions")
                            .font(.headline)
                        ForEach(service.mySeerResults) { result in
                            HStack {
                                Text("Night \(result.round): \(result.targetName)")
                                    .font(.subheadline)
                                Spacer()
                                Text(result.isWerewolf ? "Werewolf" : "Innocent")
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(result.isWerewolf ? WolfTheme.crimson : WolfTheme.emerald)
                            }
                        }
                    }
                    .wolfCard()
                }
            }
            .padding(20)
        }
        .screen()
    }

    private func nightActionLabel(for role: Role) -> String {
        switch role {
        case .werewolf: return "Confirm Hunt Target"
        case .seer: return "Inspect Player"
        case .doctor: return "Protect Player"
        case .villager: return "Continue"
        }
    }
}
