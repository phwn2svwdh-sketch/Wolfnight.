import SwiftUI

struct VoteResultView: View {
    @ObservedObject var service: GameService

    private var eliminated: Player? {
        service.state.player(withId: service.state.lastVoteEliminatedId)
    }

    private var sortedTallies: [(label: String, count: Int)] {
        service.state.lastVoteTally
            .map { key, count in
                let label = key == "skip"
                    ? "Skip Vote"
                    : (service.state.player(withId: key)?.name ?? "Unknown")
                return (label: label, count: count)
            }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.label < rhs.label
            }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                PhaseHeaderView(
                    phase: .voteResult,
                    round: service.state.round,
                    subtitle: "The votes have been counted."
                )

                VStack(spacing: 14) {
                    if let eliminated {
                        Image(systemName: "figure.walk.departure")
                            .font(.system(size: 52))
                            .foregroundColor(WolfTheme.crimson)
                        Text("\(eliminated.name) was banished")
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                        if service.state.settings.revealEliminatedRole, let role = eliminated.role {
                            HStack(spacing: 6) {
                                Image(systemName: role.symbolName)
                                Text("They were a \(role.displayName)")
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(WolfTheme.roleColor(role))
                        }
                    } else if service.state.lastVoteTie {
                        Image(systemName: "scale.3d")
                            .font(.system(size: 52))
                            .foregroundColor(WolfTheme.amber)
                        Text("The vote ended in a tie")
                            .font(.title2.weight(.bold))
                        Text("Nobody was banished today.")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                    } else {
                        Image(systemName: "hand.raised.slash.fill")
                            .font(.system(size: 52))
                            .foregroundColor(WolfTheme.emerald)
                        Text("Vote skipped")
                            .font(.title2.weight(.bold))
                        Text("The town spared everyone tonight.")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .wolfCard()

                if !sortedTallies.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ballot Breakdown")
                            .font(.headline)
                        ForEach(Array(sortedTallies.enumerated()), id: \.offset) { _, item in
                            HStack {
                                Text(item.label)
                                    .font(.subheadline)
                                Spacer()
                                Text("\(item.count) vote\(item.count == 1 ? "" : "s")")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(WolfTheme.accent)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .wolfCard()
                }

                VStack(spacing: 10) {
                    Button {
                        Task { await service.markReady() }
                    } label: {
                        Text(service.isReady ? "Waiting for others…" : "Continue to Night")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(service.isReady)

                    if service.isHost && service.mode == .online && !service.isReady {
                        Button {
                            Task { await service.advanceToNextNight() }
                        } label: {
                            Text("Start Next Night (Host)")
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
