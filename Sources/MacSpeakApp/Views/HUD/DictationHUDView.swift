import MacSpeakCore
import SwiftUI

struct DictationHUDView: View {
    @Bindable var coordinator: AppCoordinator
    let onStop: () -> Void
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(coordinator.sttCoordinator.state == .recording ? Color.red : Color.orange)
                .frame(width: 10, height: 10)

            AudioWaveformBar(
                level: coordinator.sttCoordinator.audioLevel,
                isRecording: coordinator.sttCoordinator.state == .recording
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(statusTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(previewLine)
                    .font(.callout)
                    .lineLimit(2)
                    .frame(maxWidth: 260, alignment: .leading)
            }

            Button(action: onStop) {
                Image(systemName: "stop.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .help(coordinator.t("Detener y copiar", en: "Stop & Copy"))

            Button(action: onCancel) {
                Image(systemName: "xmark.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help(coordinator.t("Cancelar", en: "Cancel"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.primary.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
        .padding(8)
    }

    private var statusTitle: String {
        switch coordinator.sttCoordinator.state {
        case .preparingModel:
            return coordinator.t("Cargando modelo…", en: "Loading model…")
        case .recording:
            return "\(coordinator.t("Escuchando", en: "Listening")) · \(coordinator.activeSTTModel.displayName)"
        case .finalizing:
            return coordinator.t("Finalizando…", en: "Finalizing…")
        default:
            return "MacSpeak"
        }
    }

    private var previewLine: String {
        let text = coordinator.sttCoordinator.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return coordinator.t("Habla ahora…", en: "Speak now…")
        }
        return String(text.suffix(120))
    }
}
