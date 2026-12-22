import SwiftUI

struct VoteView: View {
    @ObservedObject var service: GameService
    @State private var selectedTargetId: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                PhaseHeaderView(
                    phase: .vote,
                    round: service.state.round,
                    subtitle: service.isAlive
                        ? "Choose who to banish from the village, or skip the vote."
                        : "You are eliminated. Wait for the village verdict."
                )

                if let lockedChoice = service.myVoteTargetId {
                    let label = lockedChoice == "skip"
                        ? "Skip Vote"
                        : (service.state.player(withId: lockedChoice)?.name ?? "Unknown")

                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 46))
                            .foregroundColor(WolfTheme.emerald)
                        Text("Vote Submitted")
                            .font(.title3.weight(.bold))
                        Text("You voted for: \(label)")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                        Text("\(service.state.votes.count) / \(service.state.alivePlayers.count) votes cast")
                            .font(.caption)
                            .foregroundColor(WolfTheme.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .wolfCard()

                    if service.isHost {
                        Button {
                            Task { await service.resolveVotes() }
                        } label: {
                            Text("Count Votes Now")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                } else if service.isAlive {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(service.eligibleVoteTargets) { player in
                            let isSelected = selectedTargetId == player.id
                            Button {
                                selectedTargetId = player.id
                            } label: {
                                HStack(spacing: 12) {
                                    PlayerAvatarView(
                                        player: player,
                                        size: 40,
                                        tint: isSelected ? WolfTheme.crimson : WolfTheme.accent
                                    )
                                    Text(player.name)
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(isSelected ? WolfTheme.crimson : WolfTheme.textTertiary)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(isSelected ? WolfTheme.crimson.opacity(0.18) : WolfTheme.surfaceElevated)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(isSelected ? WolfTheme.crimson.opacity(0.6) : Color.clear, lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            selectedTargetId = "skip"
                        } label: {
                            let isSelected = selectedTargetId == "skip"
                            HStack(spacing: 12) {
                                Image(systemName: "hand.raised.slash.fill")
                                    .frame(width: 40, height: 40)
                                    .foregroundColor(WolfTheme.amber)
                                Text("Skip Vote")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(isSelected ? WolfTheme.amber : WolfTheme.textTertiary)
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(isSelected ? WolfTheme.amber.opacity(0.16) : WolfTheme.surfaceElevated)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(isSelected ? WolfTheme.amber.opacity(0.6) : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .wolfCard()

                    Button {
                        guard let targetId = selectedTargetId else { return }
                        Task { await service.submitVote(targetId: targetId) }
                    } label: {
                        Text(selectedTargetId == "skip" ? "Confirm Skip" : "Cast Vote")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: selectedTargetId == "skip" ? WolfTheme.amber : WolfTheme.crimson))
                    .disabled(selectedTargetId == nil)
                    .opacity(selectedTargetId == nil ? 0.55 : 1.0)
                } else {
                    VStack(spacing: 10) {
                        ProgressView()
                            .tint(WolfTheme.accent)
                        Text("Waiting for living players to vote…")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                    .wolfCard()

                    if service.isHost {
                        Button {
                            Task { await service.resolveVotes() }
                        } label: {
                            Text("Resolve Votes")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                }
            }
            .padding(20)
        }
        .screen()
    }
}
