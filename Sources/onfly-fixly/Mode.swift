import Foundation
import KeyboardShortcuts

/// A user-configurable action: a hotkey bound to a system prompt sent to the model.
/// `id` is stable and is reused as the `KeyboardShortcuts.Name` raw value so the
/// chosen shortcut survives renames and relaunches.
struct Mode: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var systemPrompt: String
    /// Optional per-mode model override. When nil, the global default model is used.
    var model: String?

    var shortcutName: KeyboardShortcuts.Name {
        KeyboardShortcuts.Name(id)
    }

    init(id: String = UUID().uuidString,
         name: String,
         systemPrompt: String,
         model: String? = nil) {
        self.id = id
        self.name = name
        self.systemPrompt = systemPrompt
        self.model = model
    }
}

extension Mode {
    static let fixPrompt = """
    You are a writing-correction engine. Fix spelling, grammar, and punctuation \
    in the user's text. Do NOT translate or change the language. Preserve the \
    original meaning, tone, formatting, and line breaks. Return ONLY the corrected \
    text — no explanations, no quotes, no preamble.
    """

    static let translatePrompt = """
    You are a translation engine. Translate the user's text into English. If it is \
    already English, translate it into Russian. Preserve formatting and line breaks. \
    Return ONLY the translated text — no explanations, no quotes, no preamble.
    """

    static let rewritePrompt = """
    You are a rewriting engine. Rewrite the user's text to be clearer, more natural \
    and professional, keeping the same language and meaning. Preserve formatting and \
    line breaks. Return ONLY the rewritten text — no explanations, no quotes, no preamble.
    """

    /// Stable ids so default shortcuts and prompts persist across launches.
    static var defaults: [Mode] {
        [
            Mode(id: "mode.fix", name: "Fix", systemPrompt: fixPrompt),
            Mode(id: "mode.translate", name: "Translate", systemPrompt: translatePrompt),
            Mode(id: "mode.rewrite", name: "Rewrite", systemPrompt: rewritePrompt)
        ]
    }
}

/// Persists the list of modes and the global default model in UserDefaults.
@MainActor
final class ModeStore: ObservableObject {
    @Published var modes: [Mode] { didSet { save() } }
    @Published var defaultModel: String { didSet { saveModel() } }

    private let modesKey = "onfly.modes"
    private let modelKey = "onfly.defaultModel"
    private let defaults = UserDefaults.standard

    init() {
        if let data = defaults.data(forKey: modesKey),
           let decoded = try? JSONDecoder().decode([Mode].self, from: data),
           !decoded.isEmpty {
            modes = decoded
        } else {
            modes = Mode.defaults
        }
        defaultModel = defaults.string(forKey: modelKey) ?? "gpt-5.4-mini"
    }

    func mode(withID id: String) -> Mode? {
        modes.first { $0.id == id }
    }

    /// Effective model for a mode: per-mode override or the global default.
    func effectiveModel(for mode: Mode) -> String {
        if let m = mode.model, !m.trimmingCharacters(in: .whitespaces).isEmpty {
            return m
        }
        return defaultModel
    }

    private func save() {
        if let data = try? JSONEncoder().encode(modes) {
            defaults.set(data, forKey: modesKey)
        }
    }

    private func saveModel() {
        defaults.set(defaultModel, forKey: modelKey)
    }
}
