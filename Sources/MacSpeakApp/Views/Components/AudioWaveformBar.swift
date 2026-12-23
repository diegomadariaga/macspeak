import SwiftUI

struct AudioWaveformBar: View {
    let level: Float
    let isRecording: Bool

    private let barCount = 12

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<barCount, id: \.self) { index in
                let centerWeight = 1.0 - abs(Double(index) - Double(barCount - 1) / 2.0) / (Double(barCount) / 2.0)
                let heightRatio = isRecording
                    ? max(0.15, min(1.0, Double(level) * (0.5 + centerWeight * 0.9)))
                    : 0.15
                Capsule()
                    .fill(isRecording ? Color.red : Color.secondary.opacity(0.35))
                    .frame(width: 3, height: CGFloat(4 + heightRatio * 18))
                    .animation(.easeOut(duration: 0.08), value: level)
            }
        }
        .frame(height: 22)
    }
}
