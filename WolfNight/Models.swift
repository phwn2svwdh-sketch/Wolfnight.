import Foundation

enum GameMode: String, Codable, Equatable {
    case online
    case offline

    var label: String {
        switch self {
        case .online: return "Online"
        case .offline: return "Offline Practice"
        }
    }
}

enum GamePhase: String, Codable, Equatable, CaseIterable {
    case lobby
    case roleReveal
    case night
    case morning
    case discussion
    case vote
    case voteResult
    case gameOver

    var title: String {
        switch self {
        case .lobby: return "Lobby"
        case .roleReveal: return "Role Reveal"
        case .night: return "Night Falls"
        case .morning: return "Dawn Breaks"
        case .discussion: return "Town Discussion"
        case .vote: return "The Vote"
        case .voteResult: return "Verdict"
        case .gameOver: return "Game Over"
        }
    }

    var symbolName: String {
        switch self {
        case .lobby: return "person.3.fill"
        case .roleReveal: return "eye.slash.fill"
        case .night: return "moon.stars.fill"
        case .morning: return "sunrise.fill"
        case .discussion: return "bubble.left.and.bubble.right.fill"
        case .vote: return "hand.raised.fill"
        case .voteResult: return "scale.3d"
        case .gameOver: return "crown.fill"
        }
    }
}

enum GameWinner: String, Codable, Equatable {
    case village
    case werewolves

    var title: String {
        switch self {
        case .village: return "The Village Wins"
        case .werewolves: return "The Werewolves Win"
        }
    }

    var subtitle: String {
        switch self {
        case .village: return "Every werewolf has been exposed and banished."
        case .werewolves: return "The pack now controls the sleeping town."
        }
    }

    var symbolName: String {
        switch self {
        case .village: return "sun.max.fill"
        case .werewolves: return "moon.fill"
        }
    }
}

enum Role: String, Codable, Equatable, CaseIterable, Identifiable {
    case werewolf
    case seer
    case doctor
    case villager

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .werewolf: return "Werewolf"
        case .seer: return "Seer"
        case .doctor: return "Doctor"
        case .villager: return "Villager"
        }
    }

    var team: GameWinner {
        self == .werewolf ? .werewolves : .village
    }

    var isWerewolf: Bool {
        self == .werewolf
    }

    var symbolName: String {
        switch self {
        case .werewolf: return "pawprint.fill"
        case .seer: return "sparkles"
        case .doctor: return "cross.case.fill"
        case .villager: return "house.fill"
        }
    }

    var shortDescription: String {
        switch self {
        case .werewolf:
            return "Each night, choose a villager to eliminate with your pack. Blend in by day."
        case .seer:
            return "Each night, inspect one player to learn whether they are a Werewolf."
        case .doctor:
            return "Each night, protect one player (including yourself) from a werewolf attack."
        case .villager:
            return "Watch closely during discussion and vote out the werewolves to save the town."
        }
    }

    var nightPrompt: String {
        switch self {
        case .werewolf: return "Choose a villager to hunt tonight."
        case .seer: return "Choose a player to reveal their true nature."
        case .doctor: return "Choose someone to protect tonight."
        case .villager: return "The town sleeps. Wait patiently for dawn."
        }
    }

    static func distribution(for playerCount: Int) -> [Role] {
        let count = max(playerCount, 4)
        let wolfCount: Int
        switch count {
        case 0...5: wolfCount = 1
        case 6...8: wolfCount = 2
        default: wolfCount = 3
        }

        var roles: [Role] = Array(repeating: .werewolf, count: wolfCount)
        roles.append(.seer)
        if count >= 5 {
            roles.append(.doctor)
        }
        while roles.count < count {
            roles.append(.villager)
        }
        return roles
    }
}

struct Player: Codable, Equatable, Identifiable {
    let id: String
    var name: String
    var isHost: Bool
    var isBot: Bool
    var isAlive: Bool
    var role: Role?

    init(
        id: String = UUID().uuidString,
        name: String,
        isHost: Bool = false,
        isBot: Bool = false,
        isAlive: Bool = true,
        role: Role? = nil
    ) {
        self.id = id
        self.name = name
        self.isHost = isHost
        self.isBot = isBot
        self.isAlive = isAlive
        self.role = role
    }

    enum CodingKeys: String, CodingKey {
        case id, name, isHost, isBot, isAlive, role
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Player"
        isHost = try container.decodeIfPresent(Bool.self, forKey: .isHost) ?? false
        isBot = try container.decodeIfPresent(Bool.self, forKey: .isBot) ?? false
        isAlive = try container.decodeIfPresent(Bool.self, forKey: .isAlive) ?? true
        role = try container.decodeIfPresent(Role.self, forKey: .role)
    }

    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

struct SeerResult: Codable, Equatable, Identifiable {
    var id: String { "\(round)-\(targetId)" }
    let targetId: String
    let targetName: String
    let isWerewolf: Bool
    let round: Int

    enum CodingKeys: String, CodingKey {
        case targetId, targetName, isWerewolf, round
    }

    init(targetId: String, targetName: String, isWerewolf: Bool, round: Int) {
        self.targetId = targetId
        self.targetName = targetName
        self.isWerewolf = isWerewolf
        self.round = round
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        targetId = try container.decodeIfPresent(String.self, forKey: .targetId) ?? ""
        targetName = try container.decodeIfPresent(String.self, forKey: .targetName) ?? "Unknown"
        isWerewolf = try container.decodeIfPresent(Bool.self, forKey: .isWerewolf) ?? false
        round = try container.decodeIfPresent(Int.self, forKey: .round) ?? 1
    }
}

struct ChatMessage: Codable, Equatable, Identifiable {
    let id: String
    let senderId: String
    let senderName: String
    let text: String
    let timestamp: TimeInterval
    var isSystem: Bool

    init(
        id: String = UUID().uuidString,
        senderId: String,
        senderName: String,
        text: String,
        timestamp: TimeInterval = Date().timeIntervalSince1970,
        isSystem: Bool = false
    ) {
        self.id = id
        self.senderId = senderId
        self.senderName = senderName
        self.text = text
        self.timestamp = timestamp
        self.isSystem = isSystem
    }

    enum CodingKeys: String, CodingKey {
        case id, senderId, senderName, text, timestamp, isSystem
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        senderId = try container.decodeIfPresent(String.self, forKey: .senderId) ?? ""
        senderName = try container.decodeIfPresent(String.self, forKey: .senderName) ?? "Town"
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        timestamp = try container.decodeIfPresent(TimeInterval.self, forKey: .timestamp) ?? 0
        isSystem = try container.decodeIfPresent(Bool.self, forKey: .isSystem) ?? false
    }
}

struct GameLogEntry: Codable, Equatable, Identifiable {
    let id: String
    let round: Int
    let phase: GamePhase
    let text: String
    let timestamp: TimeInterval

    init(
        id: String = UUID().uuidString,
        round: Int,
        phase: GamePhase,
        text: String,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.round = round
        self.phase = phase
        self.text = text
        self.timestamp = timestamp
    }

    enum CodingKeys: String, CodingKey {
        case id, round, phase, text, timestamp
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        round = try container.decodeIfPresent(Int.self, forKey: .round) ?? 0
        phase = try container.decodeIfPresent(GamePhase.self, forKey: .phase) ?? .lobby
        text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        timestamp = try container.decodeIfPresent(TimeInterval.self, forKey: .timestamp) ?? 0
    }
}

struct RoomSettings: Codable, Equatable {
    var botCount: Int
    var discussionSeconds: Int
    var revealEliminatedRole: Bool

    init(botCount: Int = 5, discussionSeconds: Int = 90, revealEliminatedRole: Bool = true) {
        self.botCount = botCount
        self.discussionSeconds = discussionSeconds
        self.revealEliminatedRole = revealEliminatedRole
    }

    enum CodingKeys: String, CodingKey {
        case botCount, discussionSeconds, revealEliminatedRole
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        botCount = try container.decodeIfPresent(Int.self, forKey: .botCount) ?? 5
        discussionSeconds = try container.decodeIfPresent(Int.self, forKey: .discussionSeconds) ?? 90
        revealEliminatedRole = try container.decodeIfPresent(Bool.self, forKey: .revealEliminatedRole) ?? true
    }
}

struct GameState: Codable, Equatable {
    var roomCode: String
    var phase: GamePhase
    var round: Int
    var hostId: String
    var players: [Player]
    var settings: RoomSettings
    var readyIds: [String]
    var nightTargets: [String: String]
    var votes: [String: String]
    var seerHistory: [String: [SeerResult]]
    var messages: [ChatMessage]
    var logs: [GameLogEntry]
    var morningSummary: String
    var morningEliminatedId: String?
    var morningSaved: Bool
    var lastVoteEliminatedId: String?
    var lastVoteTie: Bool
    var lastVoteSkipped: Bool
    var lastVoteTally: [String: Int]
    var discussionDeadline: TimeInterval?
    var winner: GameWinner?
    var roomClosed: Bool
    var updatedAt: TimeInterval

    init(
        roomCode: String = "",
        phase: GamePhase = .lobby,
        round: Int = 0,
        hostId: String = "",
        players: [Player] = [],
        settings: RoomSettings = RoomSettings(),
        readyIds: [String] = [],
        nightTargets: [String: String] = [:],
        votes: [String: String] = [:],
        seerHistory: [String: [SeerResult]] = [:],
        messages: [ChatMessage] = [],
        logs: [GameLogEntry] = [],
        morningSummary: String = "",
        morningEliminatedId: String? = nil,
        morningSaved: Bool = false,
        lastVoteEliminatedId: String? = nil,
        lastVoteTie: Bool = false,
        lastVoteSkipped: Bool = false,
        lastVoteTally: [String: Int] = [:],
        discussionDeadline: TimeInterval? = nil,
        winner: GameWinner? = nil,
        roomClosed: Bool = false,
        updatedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.roomCode = roomCode
        self.phase = phase
        self.round = round
        self.hostId = hostId
        self.players = players
        self.settings = settings
        self.readyIds = readyIds
        self.nightTargets = nightTargets
        self.votes = votes
        self.seerHistory = seerHistory
        self.messages = messages
        self.logs = logs
        self.morningSummary = morningSummary
        self.morningEliminatedId = morningEliminatedId
        self.morningSaved = morningSaved
        self.lastVoteEliminatedId = lastVoteEliminatedId
        self.lastVoteTie = lastVoteTie
        self.lastVoteSkipped = lastVoteSkipped
        self.lastVoteTally = lastVoteTally
        self.discussionDeadline = discussionDeadline
        self.winner = winner
        self.roomClosed = roomClosed
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case roomCode, phase, round, hostId, players, settings, readyIds
        case nightTargets, votes, seerHistory, messages, logs
        case morningSummary, morningEliminatedId, morningSaved
        case lastVoteEliminatedId, lastVoteTie, lastVoteSkipped, lastVoteTally
        case discussionDeadline, winner, roomClosed, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        roomCode = try c.decodeIfPresent(String.self, forKey: .roomCode) ?? ""
        phase = try c.decodeIfPresent(GamePhase.self, forKey: .phase) ?? .lobby
        round = try c.decodeIfPresent(Int.self, forKey: .round) ?? 0
        hostId = try c.decodeIfPresent(String.self, forKey: .hostId) ?? ""
        players = try c.decodeIfPresent([Player].self, forKey: .players) ?? []
        settings = try c.decodeIfPresent(RoomSettings.self, forKey: .settings) ?? RoomSettings()
        readyIds = try c.decodeIfPresent([String].self, forKey: .readyIds) ?? []
        nightTargets = try c.decodeIfPresent([String: String].self, forKey: .nightTargets) ?? [:]
        votes = try c.decodeIfPresent([String: String].self, forKey: .votes) ?? [:]
        seerHistory = try c.decodeIfPresent([String: [SeerResult]].self, forKey: .seerHistory) ?? [:]
        messages = try c.decodeIfPresent([ChatMessage].self, forKey: .messages) ?? []
        logs = try c.decodeIfPresent([GameLogEntry].self, forKey: .logs) ?? []
        morningSummary = try c.decodeIfPresent(String.self, forKey: .morningSummary) ?? ""
        morningEliminatedId = try c.decodeIfPresent(String.self, forKey: .morningEliminatedId)
        morningSaved = try c.decodeIfPresent(Bool.self, forKey: .morningSaved) ?? false
        lastVoteEliminatedId = try c.decodeIfPresent(String.self, forKey: .lastVoteEliminatedId)
        lastVoteTie = try c.decodeIfPresent(Bool.self, forKey: .lastVoteTie) ?? false
        lastVoteSkipped = try c.decodeIfPresent(Bool.self, forKey: .lastVoteSkipped) ?? false
        lastVoteTally = try c.decodeIfPresent([String: Int].self, forKey: .lastVoteTally) ?? [:]
        discussionDeadline = try c.decodeIfPresent(TimeInterval.self, forKey: .discussionDeadline)
        winner = try c.decodeIfPresent(GameWinner.self, forKey: .winner)
        roomClosed = try c.decodeIfPresent(Bool.self, forKey: .roomClosed) ?? false
        updatedAt = try c.decodeIfPresent(TimeInterval.self, forKey: .updatedAt) ?? Date().timeIntervalSince1970
    }

    var alivePlayers: [Player] {
        players.filter(\.isAlive)
    }

    var aliveWerewolves: [Player] {
        players.filter { $0.isAlive && $0.role == .werewolf }
    }

    var aliveVillagers: [Player] {
        players.filter { $0.isAlive && $0.role != .werewolf }
    }

    func player(withId id: String?) -> Player? {
        guard let id else { return nil }
        return players.first { $0.id == id }
    }
}

enum WolfNightError: LocalizedError {
    case invalidRoomCode
    case roomNotFound
    case roomAlreadyStarted
    case roomFull
    case invalidName
    case backendNotConfigured
    case networkFailure(String)
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidRoomCode:
            return "Enter a valid 5-character room code."
        case .roomNotFound:
            return "No room was found with that code."
        case .roomAlreadyStarted:
            return "That game has already started."
        case .roomFull:
            return "That room is already full."
        case .invalidName:
            return "Please enter a player name."
        case .backendNotConfigured:
            return "Online multiplayer requires Firebase keys in Config.plist."
        case .networkFailure(let message):
            return message
        case .unauthorized:
            return "Could not authenticate with Firebase. Check your API key and database rules."
        }
    }
}
