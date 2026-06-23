import SwiftUI
import Combine
import KeyboardShortcuts

struct SettingsView: View {
    @EnvironmentObject var modeStore: ModeStore
    @EnvironmentObject var controller: AppController

    /// What the sidebar can point at: the General page or a specific mode.
    private enum Selection: Hashable {
        case general
        case mode(String)
    }
    @State private var selection: Selection? = .general

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Label("General", systemImage: "gearshape")
                    .tag(Selection.general)

                Section("Modes") {
                    ForEach(modeStore.modes) { mode in
                        Label(mode.name, systemImage: "text.cursor")
                            .tag(Selection.mode(mode.id))
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 2) {
                    Button(action: addMode) { Image(systemName: "plus") }
                        .help("Add a mode")
                    Button(action: removeSelectedMode) { Image(systemName: "minus") }
                        .help("Remove mode")
                        .disabled(!isModeSelected)
                    Spacer()
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
        } detail: {
            detailView
                .frame(minWidth: 380)
        }
        .frame(width: 680, height: 480)
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection {
        case .mode(let id):
            if let index = modeStore.modes.firstIndex(where: { $0.id == id }) {
                ModeEditor(mode: $modeStore.modes[index])
            } else {
                placeholder
            }
        case .general, .none:
            GeneralSettings()
        }
    }

    private var placeholder: some View {
        Text("Select an item")
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var isModeSelected: Bool {
        if case .mode = selection { return true }
        return false
    }

    private func addMode() {
        let new = Mode(name: "New mode", systemPrompt: "Return only the edited text.")
        modeStore.modes.append(new)
        controller.refreshHotkeys()
        selection = .mode(new.id)
    }

    private func removeSelectedMode() {
        guard case .mode(let id) = selection else { return }
        modeStore.modes.removeAll { $0.id == id }
        selection = .general
    }
}

// MARK: - General

struct GeneralSettings: View {
    @EnvironmentObject var modeStore: ModeStore
    @State private var apiKey: String = ""
    @State private var hasKey = SecretStore.hasAPIKey()
    @State private var saveError: String?
    @State private var accessibilityOK = Permissions.isAccessibilityTrusted
    @State private var useCustomModel = false
    @State private var isEditingKey = false

    /// Current OpenAI chat-capable models (fast/cheap first). Account access
    /// varies and the lineup changes, so "Custom…" lets you type any id.
    private let knownModels = [
        "gpt-5.4-mini",
        "gpt-5.4-nano",
        "gpt-5.4",
        "gpt-5.5",
        "gpt-4.1-mini",
        "gpt-4o-mini"
    ]
    private let customTag = "__custom__"

    private var modelSelection: Binding<String> {
        Binding(
            get: {
                if useCustomModel { return customTag }
                return knownModels.contains(modeStore.defaultModel) ? modeStore.defaultModel : customTag
            },
            set: { newValue in
                if newValue == customTag {
                    useCustomModel = true
                } else {
                    useCustomModel = false
                    modeStore.defaultModel = newValue
                }
            }
        )
    }

    var body: some View {
        Form {
            Section("OpenAI") {
                if hasKey && !isEditingKey {
                    HStack {
                        Label("API key is set", systemImage: "checkmark.seal")
                            .foregroundStyle(.green)
                        Spacer()
                        Button("Change") { isEditingKey = true; apiKey = ""; saveError = nil }
                        Button("Remove", role: .destructive) {
                            SecretStore.deleteAPIKey()
                            hasKey = false
                            apiKey = ""
                            saveError = nil
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("API key").font(.caption).foregroundStyle(.secondary)
                        SecureField("API key", text: $apiKey, prompt: Text("sk-…"))
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                    }
                    HStack {
                        Button("Save key") {
                            if SecretStore.setAPIKey(apiKey) {
                                saveError = nil
                                apiKey = ""
                                hasKey = SecretStore.hasAPIKey()
                                isEditingKey = false
                            } else {
                                saveError = "Could not write the config file."
                            }
                        }
                        .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty)
                        if isEditingKey {
                            Button("Cancel") { isEditingKey = false; apiKey = ""; saveError = nil }
                        }
                    }
                    if let saveError {
                        Text(saveError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Default model").font(.caption).foregroundStyle(.secondary)
                    Picker("Default model", selection: modelSelection) {
                        ForEach(knownModels, id: \.self) { Text($0).tag($0) }
                        Divider()
                        Text("Custom…").tag(customTag)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if useCustomModel {
                        TextField("custom model id, e.g. gpt-4.1", text: $modeStore.defaultModel)
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                    }
                }
            }

            Section("Permissions") {
                if accessibilityOK {
                    Label("Accessibility granted", systemImage: "checkmark.seal")
                        .foregroundStyle(.green)
                } else {
                    HStack {
                        Label("Accessibility required", systemImage: "xmark.seal")
                            .foregroundStyle(.red)
                        Spacer()
                        Button("Open Accessibility Settings") {
                            Permissions.requestAccessibility()
                            Permissions.openAccessibilitySettings()
                        }
                    }
                    Text("Enable onfly-fixly in the list, then quit and reopen the app. Required to read your selection and paste the result.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            accessibilityOK = Permissions.isAccessibilityTrusted
            useCustomModel = !knownModels.contains(modeStore.defaultModel)
        }
        .onReceive(Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()) { _ in
            if !accessibilityOK { accessibilityOK = Permissions.isAccessibilityTrusted }
        }
    }
}

// MARK: - Mode editor

struct ModeEditor: View {
    @Binding var mode: Mode

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $mode.name)
                LabeledContent("Hotkey") {
                    KeyboardShortcuts.Recorder(for: mode.shortcutName)
                }
                TextField("Model", text: Binding(
                    get: { mode.model ?? "" },
                    set: { mode.model = $0.isEmpty ? nil : $0 }
                ), prompt: Text("Use default model"))
            }

            Section("System prompt") {
                TextEditor(text: $mode.systemPrompt)
                    .font(.body)
                    .frame(minHeight: 180)
                    .scrollContentBackground(.hidden)
            }
        }
        .formStyle(.grouped)
    }
}
