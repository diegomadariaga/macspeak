import MacSpeakCore
import SwiftUI

struct QuickDictationView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(coordinator.activeSTTModel.displayName)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())

                Spacer()

                AudioWaveformBar(
                    level: coordinator.sttCoordinator.audioLevel,
                    isRecording: coordinator.sttCoordinator.state == .recording
                )
            }

            TextEditor(text: $coordinator.sttCoordinator.transcript)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                .frame(minHeight: 165, maxHeight: .infinity)

            if case .error(let msg) = coordinator.sttCoordinator.state {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                Button {
                    coordinator.toggleDictation()
                } label: {
                    switch coordinator.sttCoordinator.state {
                    case .preparingModel, .finalizing:
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text(coordinator.t("Preparando…", en: "Preparing…"))
                        }
                    case .recording:
                        Label(coordinator.t("Detener", en: "Stop"), systemImage: "stop.circle.fill")
                    case .idle, .error:
                        Label(coordinator.t("Dictar", en: "Dictate"), systemImage: "mic.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(coordinator.sttCoordinator.state == .recording ? .red : .accentColor)

                Button {
                    coordinator.sttCoordinator.clearTranscript()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .disabled(coordinator.sttCoordinator.transcript.isEmpty)
                .help(coordinator.t("Limpiar texto", en: "Clear text"))

                Spacer()

                CopyConfirmButton(
                    title: coordinator.t("Copiar", en: "Copy"),
                    copiedTitle: coordinator.t("Copiado", en: "Copied"),
                    isCopied: coordinator.sttCoordinator.lastCopiedConfirmation,
                    isDisabled: coordinator.sttCoordinator.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    coordinator.sttCoordinator.copyTranscript()
                }
            }
        }
    }
}
