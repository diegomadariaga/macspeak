import SwiftUI

struct CopyConfirmButton: View {
    let title: String
    let copiedTitle: String
    let isCopied: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(
                isCopied ? copiedTitle : title,
                systemImage: isCopied ? "checkmark" : "doc.on.doc"
            )
        }
        .buttonStyle(.borderedProminent)
        .tint(isCopied ? .green : .accentColor)
        .disabled(isDisabled)
    }
}
