import MacSpeakCore
import SwiftUI

struct PopoverRootView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "waveform")
                        .font(.headline)
                        .foregroundStyle(.tint)
                    Text("MacSpeak")
                        .font(.headline)
                }

                Spacer()

                Button {
                    coordinator.openStudio(coordinator.selectedPopoverMode == .tts ? .tts : .dictation)
                } label: {
                    Label(
                        coordinator.t("Estudio", en: "Studio"),
                        systemImage: "macwindow"
                    )
                    .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    coordinator.openStudio(.settings)
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help(coordinator.t("Configuración", en: "Settings"))
            }

            Picker("", selection: $coordinator.selectedPopoverMode) {
                Text(coordinator.t("Dictado", en: "Dictation"))
                    .tag(PopoverMode.dictation)
                Text(coordinator.t("Texto a Audio", en: "Text to Speech"))
                    .tag(PopoverMode.tts)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Divider()

            Group {
                switch coordinator.selectedPopoverMode {
                case .dictation:
                    QuickDictationView(coordinator: coordinator)
                case .tts:
                    QuickTTSView(coordinator: coordinator)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(14)
        .frame(width: 390, height: 470)
    }
}
