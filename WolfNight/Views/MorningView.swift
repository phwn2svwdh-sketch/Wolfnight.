import SwiftUI

struct MorningView: View {
    @ObservedObject var service: GameService

    var body: some View {
        VStack(spacing: 24) {
            PhaseHeaderView(
                phase: .morning,
                round: service.state.round,
                subtitle: "The village gathers in the square."
            )

            Spacer()

            VStack(spacing: 16) {
                Image(systemName: service.state.morningEliminatedId == nil ? "shield.lefthalf.filled" : "heart.slash.fill")
                    .font(.system(size: 56))
                    .foregroundColor(service.state.morningEliminatedId == nil ? WolfTheme.emerald : WolfTheme.crimson)

                Text(service.state.morningSaved ? "A Narrow Escape!" : (service.state.morningEliminatedId == nil ? "A Peaceful Night" : "Tragedy at Dawn"))
                    .font(.title2.weight(.bold))

                Text(service.state.morningSummary)
                    .font(.body)
                    .foregroundColor(WolfTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .wolfCard()

            HStack(spacing: 14) {
                VStack(spacing: 4) {
                    Text("\(service.state.alivePlayers.count)")
                        .font(.title.weight(.bold))
                        .foregroundColor(WolfTheme.emerald)
                    Text("Alive")
                        .font(.caption)
                        .foregroundColor(WolfTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .wolfCard()

                VStack(spacing: 4) {
                    Text("\(service.state.players.count - service.state.alivePlayers.count)")
                        .font(.title.weight(.bold))
                        .foregroundColor(WolfTheme.crimson)
                    Text("Eliminated")
                        .font(.caption)
                        .foregroundColor(WolfTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .wolfCard()
            }

            Spacer()

            VStack(spacing: 10) {
                Button {
                    Task { await service.markReady() }
                } label: {
                    Text(service.isReady ? "Waiting for others…" : "Begin Discussion")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(service.isReady)

                if service.isHost && service.mode == .online && !service.isReady {
                    Button {
                        Task { await service.advanceToDiscussion() }
                    } label: {
                        Text("Start Discussion (Host)")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
        .padding(20)
        .screen()
    }
}
