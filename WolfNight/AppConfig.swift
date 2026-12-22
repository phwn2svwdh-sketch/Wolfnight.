import Foundation

/// Reads Firebase settings from the bundled Config.plist file.
enum AppConfig {
    private static let apiKeyPlaceholder = "YOUR_FIREBASE_WEB_API_KEY"
    private static let databaseURLPlaceholder = "https://YOUR-PROJECT-default-rtdb.firebaseio.com"

    private static var plist: [String: Any]? {
        guard let url = Bundle.main.url(forResource: "Config", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
        else {
            return nil
        }
        return dict
    }

    static var firebaseAPIKey: String? {
        guard let raw = (plist?["FIREBASE_API_KEY"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              raw != apiKeyPlaceholder,
              !raw.contains("YOUR_FIREBASE")
        else {
            return nil
        }
        return raw
    }

    static var firebaseDatabaseURL: URL? {
        guard var raw = (plist?["FIREBASE_DATABASE_URL"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              raw != databaseURLPlaceholder,
              !raw.contains("YOUR-PROJECT")
        else {
            return nil
        }
        while raw.hasSuffix("/") {
            raw.removeLast()
        }
        guard let url = URL(string: raw), url.scheme == "https" || url.scheme == "http" else {
            return nil
        }
        return url
    }

    static var hasBackend: Bool {
        firebaseAPIKey != nil && firebaseDatabaseURL != nil
    }

    static func makeOnlineStore() -> GameStore? {
        guard let apiKey = firebaseAPIKey, let databaseURL = firebaseDatabaseURL else {
            return nil
        }
        return FirebaseStore(apiKey: apiKey, databaseURL: databaseURL)
    }
}
