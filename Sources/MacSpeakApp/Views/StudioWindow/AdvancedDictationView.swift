import MacSpeakCore
import SwiftUI

struct AdvancedDictationView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var selectedEngineFilter: STTEngineKind? = nil

    private var filteredModels: [ModelCatalogEntry] {
        guard let filter = selectedEngineFilter else {
            return CuratedModelCatalog.entries
        }
        return CuratedModelCatalog.entries(for: filter)
    }

    var body: some View {
        HSplitView {
            // Left: Live Dictation Workspace
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(coordinator.t("Dictado de Voz a Texto", en: "Speech to Text Dictation"))
                        .font(.title3.weight(.semibold))
                    Spacer()
                    Picker(coordinator.t("Idioma", en: "Language"), selection: $coordinator.settings.dictationLocaleIdentifier) {
                        Text("Español (ES)").tag("es-ES")
                        Text("Español (LatAm / CL)").tag("es-419")
                        Text("English (US)").tag("en-US")
                        Text("English (UK)").tag("en-GB")
                    }
                    .frame(width: 170)
                }

                HStack(spacing: 12) {
                    Button {
                        coordinator.toggleDictation()
                    } label: {
                        Label(
                            coordinator.sttCoordinator.state == .recording
                                ? coordinator.t("Detener Dictado", en: "Stop Dictation")
                                : coordinator.t("Iniciar Dictado", en: "Start Dictation"),
                            systemImage: coordinator.sttCoordinator.state == .recording ? "stop.circle.fill" : "mic.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(coordinator.sttCoordinator.state == .recording ? .red : .accentColor)

                    AudioWaveformBar(
                        level: coordinator.sttCoordinator.audioLevel,
                        isRecording: coordinator.sttCoordinator.state == .recording
                    )

                    Spacer()

                    Text(coordinator.activeSTTModel.displayName)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.quaternary, in: Capsule())
                }

                TextEditor(text: $coordinator.sttCoordinator.transcript)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
                    .frame(minHeight: 200, maxHeight: .infinity)

                if case .error(let msg) = coordinator.sttCoordinator.state {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                HStack(spacing: 12) {
                    Toggle(coordinator.t("Auto-copiar al terminar", en: "Auto-copy on finish"), isOn: $coordinator.settings.autoCopyOnDictationFinish)
                        .toggleStyle(.checkbox)

                    Toggle(coordinator.t("Auto-pegar en app activa", en: "Auto-paste into active app"), isOn: Binding(
                        get: { coordinator.settings.autoPasteOnDictationFinish },
                        set: { enabled in
                            coordinator.setAutoPasteEnabled(enabled)
                        }
                    ))
                    .toggleStyle(.checkbox)

                    Spacer()

                    Button(coordinator.t("Limpiar", en: "Clear")) {
                        coordinator.sttCoordinator.clearTranscript()
                    }
                    .disabled(coordinator.sttCoordinator.transcript.isEmpty)

                    CopyConfirmButton(
                        title: coordinator.t("Copiar texto", en: "Copy text"),
                        copiedTitle: coordinator.t("¡Copiado!", en: "Copied!"),
                        isCopied: coordinator.sttCoordinator.lastCopiedConfirmation,
                        isDisabled: coordinator.sttCoordinator.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        coordinator.sttCoordinator.copyTranscript()
                    }
                }
            }
            .padding(16)
            .frame(minWidth: 380)

            // Right: Curated Hugging Face Model Catalog & Engine Selector
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(coordinator.t("Motores y Modelos", en: "Engines & Models"))
                        .font(.headline)
                    Spacer()
                    Button(coordinator.t("Liberar RAM", en: "Unload RAM")) {
                        Task { await coordinator.sttCoordinator.unloadActiveModelNow() }
                    }
                    .controlSize(.small)
                }

                Picker("", selection: $selectedEngineFilter) {
                    Text(coordinator.t("Todos", en: "All")).tag(STTEngineKind?.none)
                    Text("Apple").tag(STTEngineKind?.some(.appleNative))
                    Text("WhisperKit").tag(STTEngineKind?.some(.whisperKit))
                    Text("sherpa-onnx").tag(STTEngineKind?.some(.sherpaOnnx))
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredModels) { entry in
                            modelCard(entry)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(12)
            .frame(minWidth: 300, idealWidth: 350, maxWidth: 420)
        }
    }

    @ViewBuilder
    private func modelCard(_ entry: ModelCatalogEntry) -> some View {
        let isActive = coordinator.settings.activeSTTModelID == entry.id
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.displayName)
                        .font(.subheadline.weight(.semibold))
                    Text(coordinator.t(entry.summaryES, en: entry.summaryEN))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if isActive {
                    Text(coordinator.t("Activo", en: "Active"))
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(.tint.opacity(0.18), in: Capsule())
                        .foregroundStyle(.tint)
                }
            }

            HStack(spacing: 8) {
                Label(entry.languages.joined(separator: ", "), systemImage: "globe")
                if entry.diskSizeMB > 0 {
                    Label("\(entry.diskSizeMB) MB", systemImage: "internaldrive")
                }
                Label("~\(entry.estimatedRAMMB) MB RAM", systemImage: "memorychip")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            HStack {
                Text("\(coordinator.t("Velocidad", en: "Speed")): \(String(repeating: "★", count: entry.speedRating))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text("·")
                    .foregroundStyle(.secondary)
                Text("\(coordinator.t("Precisión", en: "Accuracy")): \(String(repeating: "★", count: entry.accuracyRating))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                modelActionView(entry: entry, isActive: isActive)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isActive ? Color.accentColor.opacity(0.08) : Color.secondary.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isActive ? Color.accentColor.opacity(0.45) : Color.clear, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func modelActionView(entry: ModelCatalogEntry, isActive: Bool) -> some View {
        let state = coordinator.modelDownloadManager.state(for: entry)
        switch state {
        case .builtIn:
            Button(isActive ? coordinator.t("En uso", en: "In Use") : coordinator.t("Activar", en: "Activate")) {
                coordinator.settings.activeSTTModelID = entry.id
            }
            .controlSize(.small)
            .disabled(isActive)

        case .notInstalled:
            Button {
                coordinator.downloadModel(entry)
            } label: {
                Label(coordinator.t("Descargar", en: "Download"), systemImage: "arrow.down.circle")
            }
            .controlSize(.small)

        case .downloading(let progress, let downloaded, let total):
            HStack(spacing: 6) {
                ProgressView(value: progress)
                    .frame(width: 72)
                Text("\(Int(progress * 100))% (\(ByteCountFormatter.string(fromByteCount: downloaded, countStyle: .file))/\(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button {
                    coordinator.modelDownloadManager.cancelDownload(for: entry)
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .buttonStyle(.borderless)
            }

        case .validating:
            HStack(spacing: 4) {
                ProgressView().controlSize(.mini)
                Text(coordinator.t("Validando…", en: "Validating…"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

        case .installed(let diskBytes):
            HStack(spacing: 6) {
                Text(ByteCountFormatter.string(fromByteCount: diskBytes, countStyle: .file))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button(isActive ? coordinator.t("En uso", en: "In Use") : coordinator.t("Activar", en: "Activate")) {
                    coordinator.settings.activeSTTModelID = entry.id
                }
                .controlSize(.small)
                .disabled(isActive)

                Button(role: .destructive) {
                    coordinator.deleteModel(entry)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help(coordinator.t("Eliminar modelo del disco", en: "Delete model from disk"))
            }

        case .failed(let message):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(message)
                Button(coordinator.t("Reintentar", en: "Retry")) {
                    coordinator.downloadModel(entry)
                }
                .controlSize(.small)
            }
        }
    }
}
