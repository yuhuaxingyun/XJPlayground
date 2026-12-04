import SwiftUI
import UIKit
import AudioToolbox

enum GameFeedback {
    static func success() {
        if UserDefaults.standard.object(forKey: "hapticsEnabled") as? Bool ?? true {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        if UserDefaults.standard.object(forKey: "soundEnabled") as? Bool ?? true {
            AudioServicesPlaySystemSound(1104)
        }
    }

    static func tap() {
        if UserDefaults.standard.object(forKey: "hapticsEnabled") as? Bool ?? true {
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }
}

struct GameStat: View {
    let title: String
    let value: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.bold()).monospacedDigit()
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: value)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}
