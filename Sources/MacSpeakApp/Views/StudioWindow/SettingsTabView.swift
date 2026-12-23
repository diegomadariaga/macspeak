import MacSpeakCore
import SwiftUI

struct SettingsTabView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var apiKeyInput: String = ""
    @State private var statusMessage: String?
    @State private var isError: Bool = false
    @State private var isTestingConnection: Bool = false
    @State private var launchAtLogin = LaunchAtLoginController()
    @State private var updateStatus: String?
    @State private var isCheckingUpdates: Bool = false

    var body: some View {
        Form {
            Section(coordinator.t("Credenciales de Gemini TTS (Llavero de macOS)", en: "Gemini TTS Credentials (macOS Keychain)")) {
                HStack {
                    Image(systemName: coordinator.hasGeminiAPIKey ? "checkmark.shield.fill" : "exclamationmark.shield")
                        .foregroundStyle(coordinator.hasGeminiAPIKey ? .green : .orange)
                    Text(
                        coordinator.hasGeminiAPIKey
                            ? coordinator.t("API Key guardada de forma segura en el Llavero de macOS.", en: "API Key securely stored in macOS Keychain.")
                            : coordinator.t("Sin API Key configurada.", en: "No API Key configured.")
                    )
                    .font(.callout)
                }

                HStack {
                    SecureField(
                        coordinator.t("Introduce tu Gemini API Key…", en: "Enter your Gemini API Key…"),
                        text: $apiKeyInput
                    )
                    .textFieldStyle(.roundedBorder)

                    Button(coordinator.t("Guardar", en: "Save")) {
                        do {
                            try coordinator.saveGeminiAPIKey(apiKeyInput)
                            apiKeyInput = ""
                            isError = false
                            statusMessage = coordinator.t("Clave guardada en el Llavero.", en: "Key saved to Keychain.")
                        } catch {
                            isError = true
                            statusMessage = error.localizedDescription
                        }
                    }
                    .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if coordinator.hasGeminiAPIKey {
                        Button(coordinator.t("Probar conexión", en: "Test Connection")) {
                            isTestingConnection = true
                            statusMessage = nil
                            Task {
                                defer { isTestingConnection = false }
                                do {
                                    try await coordinator.ttsCoordinator.validateCredentials(modelID: coordinator.settings.ttsModelID)
                                    isError = false
                                    statusMessage = coordinator.t("Conexión verificada con Gemini TTS.", en: "Connection verified with Gemini TTS.")
                                } catch {
                                    isError = true
                                    statusMessage = error.localizedDescription
                                }
                            }
                        }
                        .disabled(isTestingConnection)

                        Button(coordinator.t("Eliminar", en: "Delete"), role: .destructive) {
                            do {
                                try coordinator.deleteGeminiAPIKey()
                                isError = false
                                statusMessage = coordinator.t("Clave eliminada del Llavero.", en: "Key removed from Keychain.")
                            } catch {
                                isError = true
                                statusMessage = error.localizedDescription
                            }
                        }
                    }
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(isError ? .red : .secondary)
                }
            }

            Section(coordinator.t("Permisos de macOS", en: "macOS Permissions")) {
                permissionRow(
                    title: coordinator.t("Micrófono", en: "Microphone"),
                    authorized: coordinator.permissions.microphone == .authorized,
                    kind: .microphone
                )
                permissionRow(
                    title: coordinator.t("Reconocimiento de Voz (Apple)", en: "Speech Recognition (Apple)"),
                    authorized: coordinator.permissions.speechRecognition == .authorized,
                    kind: .speechRecognition
                )
                permissionRow(
                    title: coordinator.t("Accesibilidad (opcional, solo auto-pegado)", en: "Accessibility (optional, auto-paste only)"),
                    authorized: coordinator.permissions.accessibilityTrusted,
                    kind: .accessibility
                )
            }

            Section(coordinator.t("Dispositivos de Audio", en: "Audio Devices")) {
                Picker(coordinator.t("Micrófono de entrada", en: "Input Microphone"), selection: $coordinator.settings.preferredInputDeviceUID) {
                    Text(coordinator.t("Predeterminado del sistema", en: "System Default")).tag("")
                    ForEach(coordinator.inputDevices) { device in
                        Text(device.name).tag(device.id)
                    }
                }

                Picker(coordinator.t("Salida de audio", en: "Audio Output"), selection: $coordinator.settings.preferredOutputDeviceUID) {
                    Text(coordinator.t("Predeterminado del sistema", en: "System Default")).tag("")
                    ForEach(coordinator.outputDevices) { device in
                        Text(device.name).tag(device.id)
                    }
                }
            }

            Section(coordinator.t("Atajos Globales y HUD (Carbon, sin Accesibilidad)", en: "Global Shortcuts & HUD (Carbon, no Accessibility required)")) {
                Toggle(coordinator.t("Habilitar atajos globales", en: "Enable global shortcuts"), isOn: $coordinator.settings.enableGlobalHotKeys)
                HStack {
                    Text(coordinator.t("Alternar dictado", en: "Toggle Dictation"))
                    Spacer()
                    Text(coordinator.settings.dictationHotKey.displayLabel)
                        .font(.callout.monospaced())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                }
                HStack {
                    Text(coordinator.t("Leer portapapeles en voz alta", en: "Speak Clipboard Aloud"))
                    Spacer()
                    Text(coordinator.settings.readClipboardHotKey.displayLabel)
                        .font(.callout.monospaced())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                }
                Toggle(coordinator.t("Mostrar mini-HUD flotante al dictar con atajo global", en: "Show floating mini-HUD on global hotkey dictation"), isOn: $coordinator.settings.showFloatingHUDOnHotKey)
            }

            Section(coordinator.t("General", en: "General")) {
                Picker(coordinator.t("Idioma de interfaz", en: "Interface Language"), selection: $coordinator.settings.uiLanguage) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }

                Picker(coordinator.t("Modo inicial del popover", en: "Default Popover Mode"), selection: $coordinator.settings.defaultPopoverMode) {
                    Text(coordinator.t("Dictado", en: "Dictation")).tag(PopoverMode.dictation)
                    Text(coordinator.t("Texto a Audio", en: "Text to Speech")).tag(PopoverMode.tts)
                }

                Picker(coordinator.t("Auto-descarga de modelos locales de RAM", en: "Local Model RAM Auto-Unload"), selection: $coordinator.settings.modelUnloadPolicy) {
                    Text(coordinator.t("Inmediato al terminar", en: "Immediately after dictation")).tag(ModelUnloadPolicy.immediate)
                    Text(coordinator.t("Tras 1 minuto", en: "After 1 minute")).tag(ModelUnloadPolicy.oneMinute)
                    Text(coordinator.t("Tras 5 minutos", en: "After 5 minutes")).tag(ModelUnloadPolicy.fiveMinutes)
                    Text(coordinator.t("Tras 15 minutos", en: "After 15 minutes")).tag(ModelUnloadPolicy.fifteenMinutes)
                    Text(coordinator.t("Mantener en RAM", en: "Keep in RAM")).tag(ModelUnloadPolicy.keepLoaded)
                }

                Toggle(
                    coordinator.t("Abrir MacSpeak al iniciar sesión", en: "Launch MacSpeak at login"),
                    isOn: Binding(
                        get: { launchAtLogin.isEnabled },
                        set: { launchAtLogin.setEnabled($0) }
                    )
                )

                HStack {
                    Button(coordinator.t("Buscar actualizaciones…", en: "Check for Updates…")) {
                        isCheckingUpdates = true
                        updateStatus = nil
                        Task {
                            defer { isCheckingUpdates = false }
                            do {
                                let service = UpdateService()
                                let current = UpdateService.currentAppVersion()
                                if let latest = try await service.fetchLatestRelease() {
                                    if latest.version > current {
                                        updateStatus = coordinator.t("Nueva versión disponible: \(latest.tagName)", en: "New version available: \(latest.tagName)")
                                        NSWorkspace.shared.open(latest.htmlURL)
                                    } else {
                                        updateStatus = coordinator.t("MacSpeak está actualizado (v\(current)).", en: "MacSpeak is up to date (v\(current)).")
                                    }
                                } else {
                                    updateStatus = coordinator.t("Sin releases publicados aún.", en: "No published releases yet.")
                                }
                            } catch {
                                updateStatus = error.localizedDescription
                            }
                        }
                    }
                    .disabled(isCheckingUpdates)

                    if let updateStatus {
                        Text(updateStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .onAppear {
            coordinator.refreshPermissions()
            coordinator.refreshAPIKeyStatus()
        }
    }

    private func permissionRow(title: String, authorized: Bool, kind: PermissionKind) -> some View {
        HStack {
            Image(systemName: authorized ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(authorized ? .green : .orange)
            Text(title)
            Spacer()
            if !authorized {
                Button(coordinator.t("Abrir Ajustes", en: "Open Settings")) {
                    coordinator.permissionsManager.openSystemSettings(for: kind)
                }
                .controlSize(.small)
            } else {
                Text(coordinator.t("Autorizado", en: "Authorized"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
