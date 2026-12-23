import AppKit
import MacSpeakCore
import SwiftUI
import UniformTypeIdentifiers

struct AdvancedTTSView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var voiceSearch: String = ""
    @State private var exportStatus: String?
    @State private var exportIsError: Bool = false

    private var filteredVoices: [GeminiVoice] {
        let q = voiceSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return GeminiVoiceCatalog.voices }
        return GeminiVoiceCatalog.voices.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.characteristic.localizedCaseInsensitiveContains(q)
                || $0.characteristicES.localizedCaseInsensitiveContains(q)
        }
    }

    private var filteredSystemVoices: [SystemVoice] {
        let q = voiceSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return coordinator.systemVoices }
        return coordinator.systemVoices.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.language.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                // Left: Editor + Engine Controls + Player
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(coordinator.t("Estudio de Texto a Audio", en: "Text to Speech Studio"))
                            .font(.title3.weight(.semibold))
                        Spacer()
                        Picker("", selection: $coordinator.settings.ttsEngine) {
                            Text(coordinator.t("macOS (Local)", en: "macOS (Local)")).tag(TTSEngine.appleNative)
                            Text("Gemini TTS").tag(TTSEngine.gemini)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 220)
                    }

                    HStack {
                        let chunks = TextChunker.chunk(coordinator.ttsText).count
                        Text("\(coordinator.ttsText.count) \(coordinator.t("caracteres", en: "chars")) · \(chunks) \(coordinator.t("bloque(s)", en: "chunk(s)"))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    if coordinator.settings.ttsEngine == .gemini {
                        // Model & quick tone controls
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(coordinator.t("Modelo Gemini TTS", en: "Gemini TTS Model"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                HStack(spacing: 6) {
                                    Menu {
                                        ForEach(GeminiVoiceCatalog.defaultModels) { model in
                                            Button("\(model.displayName) (\(model.id))") {
                                                coordinator.settings.ttsModelID = model.id
                                            }
                                        }
                                    } label: {
                                        Image(systemName: "chevron.down.circle")
                                    }
                                    .menuStyle(.borderlessButton)
                                    .fixedSize()

                                    TextField("gemini-2.5-flash-preview-tts", text: $coordinator.settings.ttsModelID)
                                        .textFieldStyle(.roundedBorder)
                                }
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(coordinator.t("Perfil de tono", en: "Tone Preset"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Picker("", selection: $coordinator.settings.ttsStylePreset) {
                                    ForEach(TTSStylePreset.allCases) { preset in
                                        Text(presetLabel(preset)).tag(preset)
                                    }
                                }
                                .labelsHidden()
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(coordinator.t("Instrucción expresiva libre (entonación, emoción, ritmo o acento)", en: "Natural-language style direction (emotion, pacing, accent)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField(
                                coordinator.t("Ej.: Lee como un narrador de podcast cálido, haciendo pausas breves…", en: "e.g., Read like a warm podcast host with brief thoughtful pauses…"),
                                text: $coordinator.settings.ttsCustomStyleInstruction
                            )
                            .textFieldStyle(.roundedBorder)
                        }
                    } else {
                        HStack(spacing: 10) {
                            Image(systemName: "desktopcomputer")
                                .foregroundStyle(.secondary)
                            Text(
                                coordinator.t(
                                    "Motor nativo de macOS (AVSpeechSynthesizer): 100% local, sin conexión ni API Key. Puedes descargar voces Mejoradas o Premium en Ajustes de macOS.",
                                    en: "Native macOS engine (AVSpeechSynthesizer): 100% local, offline, no API Key. Download Enhanced or Premium voices in macOS Settings."
                                )
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            Spacer()
                            Button(coordinator.t("Voces de macOS…", en: "macOS Voices…")) {
                                coordinator.openSpokenContentSettings()
                            }
                            .controlSize(.small)
                        }
                        .padding(10)
                        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                    }

                    TextEditor(text: $coordinator.ttsText)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
                        .frame(minHeight: 200, maxHeight: .infinity)

                    if case .error(let msg) = coordinator.ttsCoordinator.state {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    if let exportStatus {
                        Text(exportStatus)
                            .font(.caption)
                            .foregroundStyle(exportIsError ? .red : .green)
                    }

                    // Transport & Export bar
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Text(formatTime(coordinator.ttsCoordinator.currentTime))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Slider(
                                value: Binding(
                                    get: { coordinator.ttsCoordinator.currentTime },
                                    set: { coordinator.ttsCoordinator.seek(to: $0, rate: coordinator.settings.ttsPlaybackRate) }
                                ),
                                in: 0...max(coordinator.ttsCoordinator.totalDuration, 0.01)
                            )
                            .disabled(!coordinator.ttsCoordinator.hasCachedAudio)
                            Text(formatTime(coordinator.ttsCoordinator.totalDuration))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        HStack(spacing: 10) {
                            Button {
                                coordinator.toggleTTSPlayback()
                            } label: {
                                Label(
                                    coordinator.ttsCoordinator.state == .playing
                                        ? coordinator.t("Pausar", en: "Pause")
                                        : coordinator.t("Sintetizar y Reproducir", en: "Synthesize & Play"),
                                    systemImage: coordinator.ttsCoordinator.state == .playing ? "pause.fill" : "play.fill"
                                )
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(coordinator.ttsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !coordinator.canSynthesizeCurrentEngine)

                            Button {
                                coordinator.ttsCoordinator.cancelAndStop()
                            } label: {
                                Image(systemName: "stop.fill")
                            }
                            .disabled(coordinator.ttsCoordinator.state == .idle)

                            HStack(spacing: 4) {
                                Text(String(format: "%.2gx", coordinator.settings.ttsPlaybackRate))
                                    .font(.caption.monospacedDigit())
                                    .frame(width: 36, alignment: .trailing)
                                Slider(value: $coordinator.settings.ttsPlaybackRate, in: 0.5...2.0, step: 0.1)
                                    .frame(width: 90)
                            }

                            Spacer()

                            Menu {
                                Button(coordinator.t("Guardar como WAV (sin pérdida)…", en: "Save as WAV (lossless)…")) {
                                    exportAudio(format: .wav)
                                }
                                Button(coordinator.t("Guardar como M4A (AAC)…", en: "Save as M4A (AAC)…")) {
                                    exportAudio(format: .m4a)
                                }
                            } label: {
                                Label(coordinator.t("Exportar", en: "Export"), systemImage: "square.and.arrow.down")
                            }
                            .disabled(!coordinator.ttsCoordinator.hasCachedAudio)
                        }
                    }
                }
                .padding(16)
                .frame(minWidth: 420)

                // Right: Voice Catalog (macOS System or Gemini)
                VStack(alignment: .leading, spacing: 8) {
                    if coordinator.settings.ttsEngine == .gemini {
                        Text(coordinator.t("Catálogo de Voces (30)", en: "Voice Catalog (30)"))
                            .font(.headline)

                        TextField(coordinator.t("Buscar voz o estilo…", en: "Search voice or style…"), text: $voiceSearch)
                            .textFieldStyle(.roundedBorder)

                        List(filteredVoices) { voice in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(voice.name)
                                        .font(.body.weight(coordinator.settings.ttsVoiceID == voice.name ? .semibold : .regular))
                                    Text(coordinator.t(voice.characteristicES, en: voice.characteristic))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if coordinator.settings.ttsVoiceID == voice.name {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.tint)
                                }
                                Button {
                                    coordinator.settings.ttsVoiceID = voice.name
                                    coordinator.previewVoice(voice)
                                } label: {
                                    Image(systemName: "play.circle")
                                }
                                .buttonStyle(.borderless)
                                .disabled(!coordinator.hasGeminiAPIKey)
                                .help(coordinator.t("Probar voz", en: "Preview voice"))
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                coordinator.settings.ttsVoiceID = voice.name
                            }
                        }
                        .listStyle(.inset)
                    } else {
                        HStack {
                            Text(coordinator.t("Voces de macOS (\(coordinator.systemVoices.count))", en: "macOS Voices (\(coordinator.systemVoices.count))"))
                                .font(.headline)
                            Spacer()
                            Button {
                                coordinator.refreshSystemVoices()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .buttonStyle(.borderless)
                            .help(coordinator.t("Actualizar lista de voces", en: "Refresh voice list"))
                        }

                        TextField(coordinator.t("Buscar voz o idioma (ej. es, en)…", en: "Search voice or language (e.g. es, en)…"), text: $voiceSearch)
                            .textFieldStyle(.roundedBorder)

                        List(filteredSystemVoices) { voice in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text(voice.name)
                                            .font(.body.weight(coordinator.settings.appleTTSVoiceID == voice.id ? .semibold : .regular))
                                        if voice.quality == .premium {
                                            Text("Premium")
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(.blue.opacity(0.15), in: Capsule())
                                                .foregroundStyle(.blue)
                                        } else if voice.quality == .enhanced {
                                            Text(coordinator.t("Mejorada", en: "Enhanced"))
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(.green.opacity(0.15), in: Capsule())
                                                .foregroundStyle(.green)
                                        }
                                    }
                                    Text(voice.language)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if coordinator.settings.appleTTSVoiceID == voice.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.tint)
                                }
                                Button {
                                    coordinator.settings.appleTTSVoiceID = voice.id
                                    coordinator.previewSystemVoice(voice)
                                } label: {
                                    Image(systemName: "play.circle")
                                }
                                .buttonStyle(.borderless)
                                .help(coordinator.t("Probar voz", en: "Preview voice"))
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                coordinator.settings.appleTTSVoiceID = voice.id
                            }
                        }
                        .listStyle(.inset)
                    }
                }
                .padding(12)
                .frame(minWidth: 230, idealWidth: 260, maxWidth: 320)
            }
        }
    }

    private func presetLabel(_ preset: TTSStylePreset) -> String {
        switch preset {
        case .natural: return coordinator.t("Natural", en: "Natural")
        case .news: return coordinator.t("Noticias", en: "News")
        case .warm: return coordinator.t("Cálido", en: "Warm")
        case .didactic: return coordinator.t("Didáctico", en: "Didactic")
        case .energetic: return coordinator.t("Enérgico", en: "Energetic")
        case .calm: return coordinator.t("Calmo / Suave", en: "Calm / Soft")
        }
    }

    private func exportAudio(format: AudioExportFormat) {
        let panel = NSSavePanel()
        let safeVoice = coordinator.activeVoiceDisplayName.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "MacSpeak-\(safeVoice).\(format.fileExtension)"
        panel.allowedContentTypes = format == .wav ? [.wav] : [.mpeg4Audio]
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        Task {
            do {
                try await coordinator.ttsCoordinator.exportCachedAudio(format: format, to: url)
                exportIsError = false
                exportStatus = coordinator.t("Audio exportado en \(url.lastPathComponent)", en: "Exported audio to \(url.lastPathComponent)")
            } catch {
                exportIsError = true
                exportStatus = error.localizedDescription
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
