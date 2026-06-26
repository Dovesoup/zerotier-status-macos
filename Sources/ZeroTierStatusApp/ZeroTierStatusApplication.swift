import SwiftUI
import ZeroTierStatusCore

@main
struct ZeroTierStatusApplication: App {
    @StateObject private var store = StatusStore()

    var body: some Scene {
        MenuBarExtra {
            StatusMenuView(store: store)
        } label: {
            Image(systemName: symbolName(for: store.display.kind))
                .accessibilityLabel(store.display.summary)
        }
        .menuBarExtraStyle(.menu)
    }

    private func symbolName(for kind: DisplayKind) -> String {
        switch kind {
        case .connected:
            "circle.fill"
        case .fallback:
            "circle.lefthalf.filled"
        case .idle:
            "circle"
        case .unavailable:
            "exclamationmark.triangle.fill"
        }
    }
}
