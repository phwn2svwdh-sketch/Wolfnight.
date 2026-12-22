import SwiftUI

struct DiscussionView: View {
    @ObservedObject var service: GameService
    @State private var draftMessage = ""

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Day \(service.state.round) · Discussion")
                        .font(.title2.weight(.bold))
                    Text("\(service.state.alivePlayers.count) players remaining")
                        .font(.caption)
                        .foregroundColor(WolfTheme.textSecondary)
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    let remaining = service.discussionRemainingSeconds(now: context.date)
                    HStack(spacing: 5) {
                        Image(systemName: "timer")
                        Text(formatTime(remaining))
                            .monospacedDigit()
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(remaining <= 15 ? WolfTheme.crimson : WolfTheme.moon)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(WolfTheme.surfaceElevated))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            // Alive player strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(service.state.players) { player in
                        VStack(spacing: 4) {
                            PlayerAvatarView(
                                player: player,
                                size: 38,
                                tint: player.isAlive ? WolfTheme.accent : .gray
                            )
                            Text(player.name)
                                .font(.caption2)
                                .foregroundColor(player.isAlive ? WolfTheme.textPrimary : WolfTheme.textTertiary)
                                .strikethrough(!player.isAlive)
                                .lineLimit(1)
                        }
                        .frame(width: 58)
                    }
                }
                .padding(.horizontal, 20)
            }

            // Messages feed
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(service.state.messages) { message in
                            messageRow(message)
                                .id(message.id)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                .onChange(of: service.state.messages.count) { _ in
                    if let lastId = service.state.messages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }
            }

            // Composer & Proceed button
            VStack(spacing: 10) {
                if service.isAlive {
                    HStack(spacing: 8) {
                        TextField("Share a clue or suspicion…", text: $draftMessage)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(RoundedRectangle(cornerRadius: 12).fill(WolfTheme.surfaceElevated))

                        Button {
                            let toSend = draftMessage
                            draftMessage = ""
                            Task { await service.sendMessage(toSend) }
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 32))
                                .foregroundColor(draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? WolfTheme.textTertiary : WolfTheme.accent)
                        }
                        .disabled(draftMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } else {
                    Text("You are eliminated and cannot speak during discussion.")
                        .font(.caption)
                        .foregroundColor(WolfTheme.textTertiary)
                }

                if service.isHost {
                    Button {
                        Task { await service.advanceToVote() }
                    } label: {
                        Text("Move to Vote")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .screen()
    }

    @ViewBuilder
    private func messageRow(_ message: ChatMessage) -> some View {
        if message.isSystem {
            Text(message.text)
                .font(.caption.weight(.medium))
                .foregroundColor(WolfTheme.amber)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 12).fill(WolfTheme.amber.opacity(0.12)))
        } else {
            let isMine = message.senderId == service.playerId
            HStack {
                if isMine { Spacer(minLength: 40) }
                VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                    Text(isMine ? "You" : message.senderName)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(WolfTheme.textSecondary)
                    Text(message.text)
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isMine ? WolfTheme.accent.opacity(0.35) : WolfTheme.surface)
                        )
                }
                if !isMine { Spacer(minLength: 40) }
            }
        }
    }

    private func formatTime(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
