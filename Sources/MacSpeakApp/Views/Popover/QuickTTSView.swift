import AppKit
import MacSpeakCore
import SwiftUI

struct QuickTTSView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $coordinator.settings.ttsEngine) {
                Text(coordinator.t("macOS (Local)", en: "macOS (Local)")).tag(TTSEngine.appleNative)
                Text("Gemini TTS").tag(TTSEngine.gemini)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            if coordinator.settings.ttsEngine == .gemini && !coordinator.hasGeminiAPIKey {
                HStack(spacing: 8) {
                    Image(systemName: "key.fill")
                        .foregroundStyle(.orange)
                    Text(coordinator.t("Configura tu API Key de Gemini para sintetizar audio.", en: "Configure your Gemini API Key to synthesize speech."))
                        .font(.caption)
                    Spacer()
                    Button(coordinator.t("Ajustes", en: "Settings")) {
                        coordinator.openStudio(.settings)
                    }
                    .controlSize(.mini)
                }
                .padding(8)
                .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Button {
                    coordinator.pasteClipboardIntoTTS(autoSpeak: false)
                } label: {
                    Label(coordinator.t("Pegar", en: "Paste"), systemImage: "doc.on.clipboard")
                }
                .controlSize(.small)

                Button {
                    coordinator.pasteClipboardIntoTTS(autoSpeak: true)
                } label: {
                    Label(coordinator.t("Pegar y Leer", en: "Paste & Speak"), systemImage: "play.fill")
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .disabled(!coordinator.canSynthesizeCurrentEngine)

                Spacer()

                Text(coordinator.activeVoiceDisplayName)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())
            }

            TextEditor(text: $coordinator.ttsText)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                .frame(minHeight: 150, maxHeight: .infinity)

            if case .error(let message) = coordinator.ttsCoordinator.state {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }

            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text(formatTime(coordinator.ttsCoordinator.currentTime))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)

                    Slider(
                        value: Binding(
                            get: { coordinator.ttsCoordinator.currentTime },
                            set: { newValue in
                                coordinator.ttsCoordinator.seek(to: newValue, rate: coordinator.settings.ttsPlaybackRate)
                            }
                        ),
                        in: 0...max(coordinator.ttsCoordinator.totalDuration, 0.01)
                    )
                    .disabled(!coordinator.ttsCoordinator.hasCachedAudio)

                    Text(formatTime(coordinator.ttsCoordinator.totalDuration))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Button {
                        coordinator.toggleTTSPlayback()
                    } label: {
                        if coordinator.ttsCoordinator.state == .synthesizing {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 16, height: 16)
                        } else {
                            Image(systemName: coordinator.ttsCoordinator.state == .playing ? "pause.fill" : "play.fill")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(coordinator.ttsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !coordinator.canSynthesizeCurrentEngine)

                    Button {
                        coordinator.ttsCoordinator.cancelAndStop()
                    } label: {
                        Image(systemName: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                    .disabled(coordinator.ttsCoordinator.state == .idle)

                    Spacer()

                    HStack(spacing: 4) {
                        Text(String(format: "%.2gx", coordinator.settings.ttsPlaybackRate))
                            .font(.caption.monospacedDigit())
                            .frame(width: 34, alignment: .trailing)
                        Stepper("", value: $coordinator.settings.ttsPlaybackRate, in: 0.5...2.0, step: 0.25)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
