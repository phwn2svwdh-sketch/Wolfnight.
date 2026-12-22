import SwiftUI

struct LobbyEntryView: View {
    @ObservedObject var service: GameService
    let onBack: () -> Void

    @State private var name: String = ""
    @State private var roomCode: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                HStack {
                    Button {
                        onBack()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(WolfTheme.textSecondary)
                    }
                    Spacer()
                    Text(service.mode.label.uppercased())
                        .font(.caption.weight(.bold))
                        .tracking(1.1)
                        .foregroundColor(WolfTheme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(WolfTheme.surfaceElevated))
                }

                VStack(spacing: 8) {
                    Text(service.mode == .offline ? "Practice Table" : "Join or Host")
                        .font(.largeTitle.weight(.bold))
                    Text(service.mode == .offline
                         ? "Enter your name to start a solo match with smart bots."
                         : "Host a fresh room or join friends with a 5-letter code.")
                        .font(.subheadline)
                        .foregroundColor(WolfTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 8)

                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your Name")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(WolfTheme.textSecondary)
                        TextField("Enter display name", text: $name)
                            .textInputAutocapitalization(.words)
                            .disableAutocorrection(true)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 12).fill(WolfTheme.surfaceElevated))
                    }

                    Button {
                        Task { await service.createRoom(name: name) }
                    } label: {
                        if service.isBusy {
                            ProgressView().tint(.white)
                        } else {
                            Text(service.mode == .offline ? "Create Practice Lobby" : "Create Room")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(service.isBusy || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .wolfCard()

                if service.mode == .online {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Join Existing Room")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(WolfTheme.textSecondary)
                            TextField("5-character code", text: $roomCode)
                                .textInputAutocapitalization(.characters)
                                .disableAutocorrection(true)
                                .font(.headline.monospaced())
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 12).fill(WolfTheme.surfaceElevated))
                                .onChange(of: roomCode) { newValue in
                                    let cleaned = String(newValue.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(5))
                                    if cleaned != newValue {
                                        roomCode = cleaned
                                    }
                                }
                        }

                        Button {
                            Task { await service.joinRoom(code: roomCode, name: name) }
                        } label: {
                            Text("Join Room")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(service.isBusy || roomCode.count != 5 || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .wolfCard()
                }

                if let error = service.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(WolfTheme.crimson)
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(WolfTheme.textPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(WolfTheme.crimson.opacity(0.16)))
                }
            }
            .padding(20)
        }
        .screen()
        .onAppear {
            if name.isEmpty {
                name = service.playerName
            }
        }
    }
}
