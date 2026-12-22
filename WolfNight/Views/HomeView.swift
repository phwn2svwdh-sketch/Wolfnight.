import SwiftUI

struct HomeView: View {
    let hasBackend: Bool
    let onSelectMode: (Bool) -> Void

    @State private var showRules = false

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 24)

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(WolfTheme.accent.opacity(0.18))
                        .frame(width: 112, height: 112)
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 54))
                        .foregroundColor(WolfTheme.moon)
                }

                Text("WolfNight")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .foregroundColor(WolfTheme.moon)

                Text("Social deduction beneath the crescent moon.")
                    .font(.subheadline)
                    .foregroundColor(WolfTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            VStack(spacing: 12) {
                Button {
                    onSelectMode(true)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "sparkles")
                        Text("Play Offline with Bots")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())

                Button {
                    onSelectMode(false)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                        Text(hasBackend ? "Online Multiplayer" : "Online Multiplayer (Needs Firebase)")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(!hasBackend)
                .opacity(hasBackend ? 1.0 : 0.55)

                Button {
                    showRules = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "book.closed.fill")
                        Text("How to Play")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(WolfTheme.textSecondary)
                    .padding(.top, 6)
                }
            }
            .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(hasBackend ? WolfTheme.emerald : WolfTheme.amber)
                        .frame(width: 8, height: 8)
                    Text(hasBackend ? "Firebase backend connected" : "Offline mode active (add keys in Config.plist for online)")
                        .font(.caption)
                        .foregroundColor(WolfTheme.textTertiary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .screen()
        .sheet(isPresented: $showRules) {
            rulesSheet
        }
    }

    private var rulesSheet: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Each player receives a secret role at the start of the game. Work together—or deceive everyone—to lead your side to victory.")
                        .font(.subheadline)
                        .foregroundColor(WolfTheme.textSecondary)

                    ForEach(Role.allCases) { role in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: role.symbolName)
                                .font(.title3)
                                .foregroundColor(WolfTheme.roleColor(role))
                                .frame(width: 32, height: 32)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(role.displayName)
                                    .font(.headline)
                                Text(role.shortDescription)
                                    .font(.subheadline)
                                    .foregroundColor(WolfTheme.textSecondary)
                            }
                        }
                        .wolfCard()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Game Loop")
                            .font(.headline)
                        Text("1. Night — Werewolves pick a target, Seer inspects someone, Doctor protects someone.\n2. Dawn — The village discovers who fell or was saved.\n3. Discussion & Vote — Share clues and banish one suspect.\n4. Repeat until all Werewolves are gone or outnumber the village.")
                            .font(.subheadline)
                            .foregroundColor(WolfTheme.textSecondary)
                    }
                    .wolfCard()
                }
                .padding(20)
            }
            .screen()
            .navigationTitle("How to Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showRules = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
