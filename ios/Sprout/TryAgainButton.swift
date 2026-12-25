import SwiftUI

struct TryAgainButton: View {
    let action: () async -> Void

    var body: some View {
        Button("Try again") {
            Task { await action() }
        }
        .buttonStyle(.borderedProminent)
    }
}
