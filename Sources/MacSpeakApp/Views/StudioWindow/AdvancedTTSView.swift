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

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                // Left: Editor + Expressive Direction + Player
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(coordinator.t("Estudio de Texto a Audio", en: "Text to Speech Studio"))
                            .font(.title3.weight(.semibold))
                        Spacer()
                        let chunks = TextChunker.chunk(coordinator.ttsText).count
                        Text("\(coordinator.ttsText.count) \(coordinator.t("caracteres", en: "chars")) · \(chunks) \(coordinator.t("bloque(s)", en: "chunk(s)"))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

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
                            .disabled(coordinator.ttsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !coordinator.hasGeminiAPIKey)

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

                // Right: 30-voice Gemini catalog
                VStack(alignment: .leading, spacing: 8) {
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
        panel.nameFieldStringValue = "MacSpeak-\(coordinator.settings.ttsVoiceID).\(format.fileExtension)"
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
