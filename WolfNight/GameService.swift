import Foundation
import Combine

@MainActor
final class GameService: ObservableObject {
    @Published var state: GameState = GameState()
    @Published var inRoom: Bool = false
    @Published var roomClosed: Bool = false
    @Published var isBusy: Bool = false
    @Published var errorMessage: String?
    @Published var playerName: String

    let mode: GameMode
    let playerId: String

    private let store: GameStore
    private var botTask: Task<Void, Never>?
    private let nameStorageKey = "wolfnight.playerName"

    private static let botNames = [
        "Elena", "Marcus", "Sora", "Devon", "Freya",
        "Julian", "Nadia", "Kieran", "Tessa", "Rowan",
        "Mira", "Victor"
    ]

    private static let roomCodeAlphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    init(store: GameStore, mode: GameMode) {
        self.store = store
        self.mode = mode
        self.playerId = UUID().uuidString
        self.playerName = UserDefaults.standard.string(forKey: nameStorageKey) ?? ""
    }

    deinit {
        botTask?.cancel()
        store.stopObserving()
    }

    // MARK: - Convenience Accessors

    var me: Player? {
        state.player(withId: playerId)
    }

    var myRole: Role? {
        me?.role
    }

    var isHost: Bool {
        state.hostId == playerId || mode == .offline
    }

    var isAlive: Bool {
        me?.isAlive ?? false
    }

    var werewolfTeammates: [Player] {
        guard myRole == .werewolf else { return [] }
        return state.players.filter { $0.role == .werewolf && $0.id != playerId }
    }

    var mySeerResults: [SeerResult] {
        state.seerHistory[playerId] ?? []
    }

    var myNightTargetId: String? {
        state.nightTargets[playerId]
    }

    var myVoteTargetId: String? {
        state.votes[playerId]
    }

    var isReady: Bool {
        state.readyIds.contains(playerId)
    }

    var humanPlayers: [Player] {
        state.players.filter { !$0.isBot }
    }

    var aliveHumanPlayers: [Player] {
        state.players.filter { $0.isAlive && !$0.isBot }
    }

    var canStartGame: Bool {
        state.players.count >= 4
    }

    var expectedReadyCount: Int {
        switch state.phase {
        case .roleReveal:
            return state.players.count
        default:
            return max(state.alivePlayers.count, 1)
        }
    }

    var eligibleNightTargets: [Player] {
        guard let role = myRole, isAlive else { return [] }
        switch role {
        case .werewolf:
            return state.alivePlayers.filter { $0.role != .werewolf }
        case .seer:
            return state.alivePlayers.filter { $0.id != playerId }
        case .doctor:
            return state.alivePlayers
        case .villager:
            return []
        }
    }

    var eligibleVoteTargets: [Player] {
        state.alivePlayers.filter { $0.id != playerId }
    }

    func discussionRemainingSeconds(now: Date = Date()) -> Int {
        guard let deadline = state.discussionDeadline else {
            return state.settings.discussionSeconds
        }
        return max(0, Int(ceil(deadline - now.timeIntervalSince1970)))
    }

    // MARK: - Lobby Entry

    func createRoom(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = WolfNightError.invalidName.localizedDescription
            return
        }

        isBusy = true
        errorMessage = nil
        persistPlayerName(trimmed)

        let code = generateRoomCode()
        var players: [Player] = [
            Player(id: playerId, name: trimmed, isHost: true, isBot: false, isAlive: true)
        ]
        var settings = RoomSettings()

        if mode == .offline {
            settings.botCount = 5
            players.append(contentsOf: makeBots(count: settings.botCount))
        }

        let initial = GameState(
            roomCode: code,
            phase: .lobby,
            round: 0,
            hostId: playerId,
            players: players,
            settings: settings
        )

        do {
            let created = try await store.createRoom(initial)
            state = created
            inRoom = true
            roomClosed = false
            observeRoom(code: code)
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }

    func joinRoom(code: String, name: String) async {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = WolfNightError.invalidName.localizedDescription
            return
        }

        let normalizedCode = code
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .filter { $0.isLetter || $0.isNumber }

        guard normalizedCode.count == 5 else {
            errorMessage = WolfNightError.invalidRoomCode.localizedDescription
            return
        }

        isBusy = true
        errorMessage = nil
        persistPlayerName(trimmedName)

        do {
            guard var existing = try await store.fetchRoom(code: normalizedCode) else {
                errorMessage = WolfNightError.roomNotFound.localizedDescription
                isBusy = false
                return
            }
            if existing.roomClosed {
                errorMessage = "That room has been closed by the host."
                isBusy = false
                return
            }
            guard existing.phase == .lobby else {
                errorMessage = WolfNightError.roomAlreadyStarted.localizedDescription
                isBusy = false
                return
            }
            guard existing.players.count < 12 else {
                errorMessage = WolfNightError.roomFull.localizedDescription
                isBusy = false
                return
            }

            if !existing.players.contains(where: { $0.id == playerId }) {
                existing.players.append(
                    Player(id: playerId, name: trimmedName, isHost: false, isBot: false, isAlive: true)
                )
                try await store.saveRoom(existing)
            }

            state = existing
            inRoom = true
            roomClosed = false
            observeRoom(code: normalizedCode)
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }

    // MARK: - Lobby Controls

    func updateBotCount(_ count: Int) async {
        guard mode == .offline, state.phase == .lobby else { return }
        let clamped = min(max(count, 3), 9)
        var next = state
        next.settings.botCount = clamped
        let humans = next.players.filter { !$0.isBot }
        next.players = humans + makeBots(count: clamped)
        await commit(next)
    }

    func updateDiscussionSeconds(_ seconds: Int) async {
        guard isHost, state.phase == .lobby else { return }
        var next = state
        next.settings.discussionSeconds = min(max(seconds, 30), 300)
        await commit(next)
    }

    func updateRevealRole(_ reveal: Bool) async {
        guard isHost, state.phase == .lobby else { return }
        var next = state
        next.settings.revealEliminatedRole = reveal
        await commit(next)
    }

    func startGame() async {
        guard isHost, state.players.count >= 4 else { return }
        var next = state
        let roles = Role.distribution(for: next.players.count).shuffled()
        for idx in next.players.indices {
            next.players[idx].role = roles[idx]
            next.players[idx].isAlive = true
        }
        next.round = 1
        next.phase = .roleReveal
        next.readyIds = []
        next.nightTargets = [:]
        next.votes = [:]
        next.seerHistory = [:]
        next.messages = [
            ChatMessage(
                senderId: "system",
                senderName: "Narrator",
                text: "A chill wind sweeps across the village. The game begins.",
                isSystem: true
            )
        ]
        next.logs = [
            GameLogEntry(round: 1, phase: .roleReveal, text: "Game started with \(next.players.count) players.")
        ]
        next.morningSummary = ""
        next.morningEliminatedId = nil
        next.morningSaved = false
        next.lastVoteEliminatedId = nil
        next.lastVoteTie = false
        next.lastVoteSkipped = false
        next.lastVoteTally = [:]
        next.discussionDeadline = nil
        next.winner = nil

        await commit(next)
    }

    // MARK: - Phase Progression

    func markReady() async {
        var next = state
        if !next.readyIds.contains(playerId) {
            next.readyIds.append(playerId)
        }

        if mode == .offline {
            for bot in next.players where bot.isBot && !next.readyIds.contains(bot.id) {
                next.readyIds.append(bot.id)
            }
        }

        await commit(next)

        if isHost {
            await autoAdvanceIfReady()
        }
    }

    func advanceFromRoleReveal() async {
        guard isHost, state.phase == .roleReveal else { return }
        var next = state
        next.phase = .night
        next.readyIds = []
        next.nightTargets = [:]
        await commit(next)

        if mode == .offline && (!isAlive || myRole == .villager) {
            scheduleBotNightCompletion()
        }
    }

    // MARK: - Night Phase

    func submitNightAction(targetId: String) async {
        guard state.phase == .night, isAlive, let role = myRole, role != .villager else { return }
        var next = state
        next.nightTargets[playerId] = targetId

        if role == .seer, let target = next.player(withId: targetId) {
            let result = SeerResult(
                targetId: target.id,
                targetName: target.name,
                isWerewolf: target.role == .werewolf,
                round: next.round
            )
            var history = next.seerHistory[playerId] ?? []
            history.removeAll { $0.round == next.round }
            history.append(result)
            next.seerHistory[playerId] = history
        }

        if mode == .offline {
            fillBotNightActions(in: &next)
        }

        await commit(next)

        if isHost && allActiveNightActorsSubmitted(in: next) {
            if role == .seer {
                // Keep seer on screen briefly so they can inspect the vision before tapping Continue.
                return
            }
            await resolveNight()
        }
    }

    func resolveNight() async {
        guard isHost, state.phase == .night else { return }
        var next = state

        if mode == .offline {
            fillBotNightActions(in: &next)
        }

        let aliveWolves = next.aliveWerewolves
        var wolfTargetCounts: [String: Int] = [:]
        for wolf in aliveWolves {
            if let target = next.nightTargets[wolf.id] {
                wolfTargetCounts[target, default: 0] += 1
            }
        }
        let chosenTargetId = wolfTargetCounts.max(by: { $0.value < $1.value })?.key

        let doctor = next.alivePlayers.first { $0.role == .doctor }
        let protectedId = doctor.flatMap { next.nightTargets[$0.id] }

        if let targetId = chosenTargetId, let targetIndex = next.players.firstIndex(where: { $0.id == targetId }) {
            if targetId == protectedId {
                next.morningEliminatedId = nil
                next.morningSaved = true
                next.morningSummary = "The wolves struck in the dark, but the Doctor saved their target! Everyone wakes alive."
                next.logs.append(GameLogEntry(round: next.round, phase: .morning, text: "The Doctor saved someone from attack."))
            } else {
                next.players[targetIndex].isAlive = false
                let victim = next.players[targetIndex]
                next.morningEliminatedId = victim.id
                next.morningSaved = false
                if next.settings.revealEliminatedRole, let role = victim.role {
                    next.morningSummary = "\(victim.name) was eliminated during the night. They were a \(role.displayName)."
                } else {
                    next.morningSummary = "\(victim.name) was eliminated during the night."
                }
                next.logs.append(GameLogEntry(round: next.round, phase: .morning, text: "\(victim.name) was eliminated at night."))
            }
        } else {
            next.morningEliminatedId = nil
            next.morningSaved = false
            next.morningSummary = "The night passed quietly. No one was eliminated."
            next.logs.append(GameLogEntry(round: next.round, phase: .morning, text: "A quiet night — no one died."))
        }

        next.readyIds = []
        if let winner = evaluateWinner(in: next) {
            next.winner = winner
            next.phase = .gameOver
            next.logs.append(GameLogEntry(round: next.round, phase: .gameOver, text: winner.title))
        } else {
            next.phase = .morning
        }

        await commit(next)
    }

    // MARK: - Morning & Discussion

    func advanceToDiscussion() async {
        guard isHost, state.phase == .morning else { return }
        var next = state
        next.phase = .discussion
        next.readyIds = []
        next.discussionDeadline = Date().timeIntervalSince1970 + TimeInterval(next.settings.discussionSeconds)
        next.messages.append(
            ChatMessage(
                senderId: "system",
                senderName: "Narrator",
                text: "Day \(next.round): \(next.morningSummary)",
                isSystem: true
            )
        )
        await commit(next)

        if mode == .offline {
            scheduleBotDiscussionMessages()
        }
    }

    func sendMessage(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, state.phase == .discussion, let me = me, me.isAlive else { return }
        var next = state
        next.messages.append(
            ChatMessage(
                senderId: me.id,
                senderName: me.name,
                text: trimmed,
                timestamp: Date().timeIntervalSince1970,
                isSystem: false
            )
        )
        await commit(next)
    }

    func advanceToVote() async {
        guard isHost, state.phase == .discussion else { return }
        botTask?.cancel()
        var next = state
        next.phase = .vote
        next.votes = [:]
        next.readyIds = []
        next.discussionDeadline = nil
        await commit(next)

        if mode == .offline && !isAlive {
            scheduleBotVoteCompletion()
        }
    }

    // MARK: - Voting

    func submitVote(targetId: String) async {
        guard state.phase == .vote, isAlive else { return }
        var next = state
        next.votes[playerId] = targetId

        if mode == .offline {
            fillBotVotes(in: &next)
        }

        await commit(next)

        if isHost && next.alivePlayers.allSatisfy({ next.votes[$0.id] != nil }) {
            await resolveVotes()
        }
    }

    func resolveVotes() async {
        guard isHost, state.phase == .vote else { return }
        var next = state

        if mode == .offline {
            fillBotVotes(in: &next)
        }

        var tally: [String: Int] = [:]
        for player in next.alivePlayers {
            if let choice = next.votes[player.id] {
                tally[choice, default: 0] += 1
            }
        }
        next.lastVoteTally = tally

        let maxVotes = tally.values.max() ?? 0
        let leaders = tally.filter { $0.value == maxVotes }.map(\.key)

        if maxVotes == 0 || leaders.count > 1 {
            next.lastVoteEliminatedId = nil
            next.lastVoteTie = maxVotes > 0
            next.lastVoteSkipped = maxVotes == 0
            next.logs.append(GameLogEntry(round: next.round, phase: .voteResult, text: "Vote ended in a tie. No one was banished."))
        } else if let winnerKey = leaders.first, winnerKey == "skip" {
            next.lastVoteEliminatedId = nil
            next.lastVoteTie = false
            next.lastVoteSkipped = true
            next.logs.append(GameLogEntry(round: next.round, phase: .voteResult, text: "The village chose to skip the vote."))
        } else if let eliminatedId = leaders.first,
                  let idx = next.players.firstIndex(where: { $0.id == eliminatedId }) {
            next.players[idx].isAlive = false
            let eliminated = next.players[idx]
            next.lastVoteEliminatedId = eliminated.id
            next.lastVoteTie = false
            next.lastVoteSkipped = false
            let roleSuffix = next.settings.revealEliminatedRole ? " (\(eliminated.role?.displayName ?? "Unknown"))" : ""
            next.logs.append(GameLogEntry(round: next.round, phase: .voteResult, text: "The town banished \(eliminated.name)\(roleSuffix)."))
        }

        next.readyIds = []
        if let winner = evaluateWinner(in: next) {
            next.winner = winner
            next.phase = .gameOver
            next.logs.append(GameLogEntry(round: next.round, phase: .gameOver, text: winner.title))
        } else {
            next.phase = .voteResult
        }

        await commit(next)
    }

    func advanceToNextNight() async {
        guard isHost, state.phase == .voteResult else { return }
        var next = state
        next.round += 1
        next.phase = .night
        next.readyIds = []
        next.nightTargets = [:]
        next.votes = [:]
        await commit(next)

        if mode == .offline && (!isAlive || myRole == .villager) {
            scheduleBotNightCompletion()
        }
    }

    // MARK: - Reset / Exit

    func playAgain() async {
        guard isHost else { return }
        botTask?.cancel()
        var next = state
        next.phase = .lobby
        next.round = 0
        next.readyIds = []
        next.nightTargets = [:]
        next.votes = [:]
        next.seerHistory = [:]
        next.messages = []
        next.logs = []
        next.morningSummary = ""
        next.morningEliminatedId = nil
        next.morningSaved = false
        next.lastVoteEliminatedId = nil
        next.lastVoteTie = false
        next.lastVoteSkipped = false
        next.lastVoteTally = [:]
        next.discussionDeadline = nil
        next.winner = nil
        for idx in next.players.indices {
            next.players[idx].isAlive = true
            next.players[idx].role = nil
        }
        await commit(next)
    }

    func closeRoom() async {
        botTask?.cancel()
        var next = state
        next.roomClosed = true
        next.phase = .lobby
        try? await store.saveRoom(next)
        store.stopObserving()
        roomClosed = true
        state = next
    }

    func leave() {
        botTask?.cancel()
        store.stopObserving()
        inRoom = false
        roomClosed = false
        errorMessage = nil
        state = GameState()
    }

    // MARK: - Internal Helpers

    private func observeRoom(code: String) {
        store.startObserving(code: code) { [weak self] incoming in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.state = incoming
                if incoming.roomClosed && incoming.phase == .lobby {
                    self.roomClosed = true
                }
            }
        }
    }

    private func commit(_ next: GameState) async {
        var updated = next
        updated.updatedAt = Date().timeIntervalSince1970
        state = updated
        do {
            try await store.saveRoom(updated)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func autoAdvanceIfReady() async {
        switch state.phase {
        case .roleReveal:
            if state.players.allSatisfy({ state.readyIds.contains($0.id) }) {
                await advanceFromRoleReveal()
            }
        case .morning:
            if state.alivePlayers.allSatisfy({ state.readyIds.contains($0.id) }) {
                await advanceToDiscussion()
            }
        case .voteResult:
            if state.alivePlayers.allSatisfy({ state.readyIds.contains($0.id) }) {
                await advanceToNextNight()
            }
        default:
            break
        }
    }

    private func allActiveNightActorsSubmitted(in state: GameState) -> Bool {
        let actors = state.alivePlayers.filter { player in
            player.role == .werewolf || player.role == .seer || player.role == .doctor
        }
        return actors.allSatisfy { state.nightTargets[$0.id] != nil }
    }

    private func evaluateWinner(in state: GameState) -> GameWinner? {
        let wolves = state.aliveWerewolves.count
        let villagers = state.aliveVillagers.count
        if wolves == 0 {
            return .village
        }
        if wolves >= villagers {
            return .werewolves
        }
        return nil
    }

    private func fillBotNightActions(in state: inout GameState) {
        let aliveVillagers = state.aliveVillagers
        let alivePlayers = state.alivePlayers

        for bot in alivePlayers where bot.isBot && state.nightTargets[bot.id] == nil {
            switch bot.role {
            case .werewolf:
                if let target = aliveVillagers.randomElement() {
                    state.nightTargets[bot.id] = target.id
                }
            case .seer:
                let candidates = alivePlayers.filter { $0.id != bot.id }
                if let target = candidates.randomElement() {
                    state.nightTargets[bot.id] = target.id
                    let result = SeerResult(
                        targetId: target.id,
                        targetName: target.name,
                        isWerewolf: target.role == .werewolf,
                        round: state.round
                    )
                    var history = state.seerHistory[bot.id] ?? []
                    history.append(result)
                    state.seerHistory[bot.id] = history
                }
            case .doctor:
                if let target = alivePlayers.randomElement() {
                    state.nightTargets[bot.id] = target.id
                }
            default:
                break
            }
        }
    }

    private func fillBotVotes(in state: inout GameState) {
        let alive = state.alivePlayers
        for bot in alive where bot.isBot && state.votes[bot.id] == nil {
            let others = alive.filter { $0.id != bot.id }
            guard !others.isEmpty else {
                state.votes[bot.id] = "skip"
                continue
            }

            if bot.role == .seer,
               let confirmedWolf = state.seerHistory[bot.id]?.first(where: { result in
                   result.isWerewolf && others.contains(where: { $0.id == result.targetId })
               }) {
                state.votes[bot.id] = confirmedWolf.targetId
                continue
            }

            if bot.role == .werewolf {
                let nonWolves = others.filter { $0.role != .werewolf }
                state.votes[bot.id] = nonWolves.randomElement()?.id ?? "skip"
                continue
            }

            if Int.random(in: 0..<10) == 0 {
                state.votes[bot.id] = "skip"
            } else {
                state.votes[bot.id] = others.randomElement()?.id ?? "skip"
            }
        }
    }

    private func scheduleBotNightCompletion() {
        botTask?.cancel()
        botTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let self, self.state.phase == .night else { return }
            await self.resolveNight()
        }
    }

    private func scheduleBotVoteCompletion() {
        botTask?.cancel()
        botTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let self, self.state.phase == .vote else { return }
            await self.resolveVotes()
        }
    }

    private func scheduleBotDiscussionMessages() {
        botTask?.cancel()
        botTask = Task { [weak self] in
            guard let self else { return }
            let aliveBots = self.state.alivePlayers.filter(\.isBot).shuffled().prefix(3)
            let templates = [
                "Something felt off last night. Who's being quiet?",
                "I'm keeping an eye on %@. Anyone else suspicious?",
                "We should be careful before jumping to a vote.",
                "If the Seer found something, now is a good time to share.",
                "I don't think %@ is on our side, just a hunch.",
                "Let's compare who voted together last round."
            ]

            for (index, bot) in aliveBots.enumerated() {
                try? await Task.sleep(nanoseconds: UInt64((index + 1) * 1_600_000_000))
                guard !Task.isCancelled, self.state.phase == .discussion else { return }

                let candidates = self.state.alivePlayers.filter { $0.id != bot.id }
                let targetName = candidates.randomElement()?.name ?? "someone"
                let template = templates.randomElement() ?? templates[0]
                let text = template.replacingOccurrences(of: "%@", with: targetName)

                var next = self.state
                next.messages.append(
                    ChatMessage(
                        senderId: bot.id,
                        senderName: bot.name,
                        text: text,
                        timestamp: Date().timeIntervalSince1970
                    )
                )
                await self.commit(next)
            }
        }
    }

    private func makeBots(count: Int) -> [Player] {
        Array(Self.botNames.prefix(count)).enumerated().map { idx, botName in
            Player(id: "bot-\(idx)-\(botName.lowercased())", name: botName, isHost: false, isBot: true, isAlive: true)
        }
    }

    private func generateRoomCode() -> String {
        String((0..<5).compactMap { _ in Self.roomCodeAlphabet.randomElement() })
    }

    private func persistPlayerName(_ name: String) {
        playerName = name
        UserDefaults.standard.set(name, forKey: nameStorageKey)
    }
}
