import Foundation

/// Backing persistence/sync interface used by GameService for both offline and online play.
protocol GameStore: AnyObject {
    func createRoom(_ state: GameState) async throws -> GameState
    func fetchRoom(code: String) async throws -> GameState?
    func saveRoom(_ state: GameState) async throws
    func startObserving(code: String, onChange: @escaping (GameState) -> Void)
    func stopObserving()
}

/// In-memory store for offline practice mode against bots.
final class LocalStore: GameStore {
    private var rooms: [String: GameState] = [:]
    private var observedCode: String?
    private var onChange: ((GameState) -> Void)?

    func createRoom(_ state: GameState) async throws -> GameState {
        var copy = state
        copy.updatedAt = Date().timeIntervalSince1970
        rooms[copy.roomCode] = copy
        return copy
    }

    func fetchRoom(code: String) async throws -> GameState? {
        rooms[code]
    }

    func saveRoom(_ state: GameState) async throws {
        var copy = state
        copy.updatedAt = Date().timeIntervalSince1970
        rooms[copy.roomCode] = copy
        if observedCode == copy.roomCode {
            onChange?(copy)
        }
    }

    func startObserving(code: String, onChange: @escaping (GameState) -> Void) {
        self.observedCode = code
        self.onChange = onChange
    }

    func stopObserving() {
        self.observedCode = nil
        self.onChange = nil
    }
}

/// Zero-dependency Firebase Realtime Database REST store with anonymous Auth support.
/// Uses polling while a room is active so no external SPM Firebase SDK is required to build.
/// Note: For production deployments, lock down database rules or add server-side Cloud Functions
/// so hidden roles and night actions are not readable by other clients.
final class FirebaseStore: GameStore {
    private let apiKey: String
    private let databaseURL: URL
    private let session: URLSession
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private let stateLock = NSLock()
    private var authToken: String?
    private var pollTask: Task<Void, Never>?
    private var lastTimestamp: TimeInterval = 0

    init(apiKey: String, databaseURL: URL, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.databaseURL = databaseURL
        self.session = session
    }

    deinit {
        stopObserving()
    }

    func createRoom(_ state: GameState) async throws -> GameState {
        try await ensureAuthenticated()
        var copy = state
        copy.updatedAt = Date().timeIntervalSince1970
        try await putRoom(copy)
        setLastTimestamp(copy.updatedAt)
        return copy
    }

    func fetchRoom(code: String) async throws -> GameState? {
        try await ensureAuthenticated()
        let url = roomURL(code: code)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WolfNightError.networkFailure("Invalid response from server.")
        }

        if http.statusCode == 401 || http.statusCode == 403 {
            throw WolfNightError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            throw WolfNightError.networkFailure("Server returned HTTP \(http.statusCode).")
        }

        let trimmed = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "null" || data.isEmpty {
            return nil
        }
        return try decoder.decode(GameState.self, from: data)
    }

    func saveRoom(_ state: GameState) async throws {
        try await ensureAuthenticated()
        var copy = state
        copy.updatedAt = Date().timeIntervalSince1970
        try await putRoom(copy)
        setLastTimestamp(copy.updatedAt)
    }

    func startObserving(code: String, onChange: @escaping (GameState) -> Void) {
        stopObserving()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                do {
                    if let latest = try await self.fetchRoom(code: code),
                       self.advanceLastTimestampIfNewer(latest.updatedAt) {
                        await MainActor.run {
                            onChange(latest)
                        }
                    }
                } catch {
                    // Transient polling failures are ignored; next tick retries.
                }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
    }

    func stopObserving() {
        pollTask?.cancel()
        pollTask = nil
    }

    private func setLastTimestamp(_ timestamp: TimeInterval) {
        stateLock.lock()
        lastTimestamp = max(lastTimestamp, timestamp)
        stateLock.unlock()
    }

    private func advanceLastTimestampIfNewer(_ timestamp: TimeInterval) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        guard timestamp > lastTimestamp else { return false }
        lastTimestamp = timestamp
        return true
    }

    // MARK: - Private helpers

    private func putRoom(_ state: GameState) async throws {
        let url = roomURL(code: state.roomCode)
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(state)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WolfNightError.networkFailure("Invalid response from server.")
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw WolfNightError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            throw WolfNightError.networkFailure("Could not update room (HTTP \(http.statusCode)).")
        }
    }

    private func roomURL(code: String) -> URL {
        let safeCode = code.uppercased().filter { $0.isLetter || $0.isNumber }
        var components = URLComponents(
            url: databaseURL.appendingPathComponent("rooms").appendingPathComponent("\(safeCode).json"),
            resolvingAgainstBaseURL: false
        )!
        if let authToken {
            components.queryItems = [URLQueryItem(name: "auth", value: authToken)]
        }
        return components.url!
    }

    private func ensureAuthenticated() async throws {
        if authToken != nil { return }

        guard let url = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=\(apiKey)") else {
            throw WolfNightError.backendNotConfigured
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("{\"returnSecureToken\":true}".utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WolfNightError.networkFailure("Authentication failed.")
        }

        // If anonymous auth is disabled on the Firebase project, fall back to unauthenticated
        // requests so open/test-mode RTDB instances still work.
        if (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let idToken = json["idToken"] as? String {
            authToken = idToken
        }
    }
}
