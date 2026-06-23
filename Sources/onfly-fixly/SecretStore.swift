import Foundation

/// Stores the OpenAI API key in a private, owner-only file under Application
/// Support — `~/Library/Application Support/onfly-fixly/config.json` (chmod
/// 0600). Chosen over the Keychain on purpose: for a locally-built, ad-hoc-signed
/// single-user utility the Keychain's per-app ACL triggers a system prompt on
/// every rebuild without a meaningful security gain. If this app is ever
/// distributed with a stable Developer ID signature, swap this back to a Keychain
/// implementation behind the same API.
enum SecretStore {
    private struct Config: Codable {
        var openaiAPIKey: String?
    }

    private static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask).first!
        return base.appendingPathComponent("onfly-fixly", isDirectory: true)
    }

    private static var fileURL: URL {
        dir.appendingPathComponent("config.json")
    }

    private static func load() -> Config {
        guard let data = try? Data(contentsOf: fileURL),
              let cfg = try? JSONDecoder().decode(Config.self, from: data) else {
            return Config()
        }
        return cfg
    }

    @discardableResult
    private static func save(_ cfg: Config) -> Bool {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: 0o700])
            let data = try JSONEncoder().encode(cfg)
            try data.write(to: fileURL, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
            return true
        } catch {
            return false
        }
    }

    /// Writes (or clears) the API key. Returns true on success.
    @discardableResult
    static func setAPIKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        var cfg = load()
        cfg.openaiAPIKey = trimmed.isEmpty ? nil : trimmed
        return save(cfg)
    }

    static func apiKey() -> String? {
        guard let key = load().openaiAPIKey, !key.isEmpty else { return nil }
        return key
    }

    static func hasAPIKey() -> Bool {
        apiKey() != nil
    }

    @discardableResult
    static func deleteAPIKey() -> Bool {
        var cfg = load()
        cfg.openaiAPIKey = nil
        return save(cfg)
    }
}
