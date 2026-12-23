import MacSpeakCore
import SwiftUI

struct StudioWindowView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        NavigationSplitView {
            List(StudioSection.allCases, selection: $coordinator.selectedStudioSection) { section in
                Label(title(for: section), systemImage: icon(for: section))
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 240)
            .listStyle(.sidebar)
        } detail: {
            switch coordinator.selectedStudioSection {
            case .tts:
                AdvancedTTSView(coordinator: coordinator)
            case .dictation:
                AdvancedDictationView(coordinator: coordinator)
            case .settings:
                SettingsTabView(coordinator: coordinator)
            }
        }
        .frame(minWidth: 820, minHeight: 560)
    }

    private func title(for section: StudioSection) -> String {
        switch section {
        case .tts: return coordinator.t("Texto a Audio", en: "Text to Speech")
        case .dictation: return coordinator.t("Dictado y Modelos", en: "Dictation & Models")
        case .settings: return coordinator.t("Configuración", en: "Settings")
        }
    }

    private func icon(for section: StudioSection) -> String {
        switch section {
        case .tts: return "speaker.wave.2"
        case .dictation: return "mic"
        case .settings: return "gearshape"
        }
    }
}
