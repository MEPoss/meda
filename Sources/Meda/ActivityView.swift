import SwiftUI

struct ActivityView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let activity: Activity

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(activity.title)
                Spacer()
                if activity.total > 0 {
                    Text("\(activity.done) di \(activity.total)").monospacedDigit().foregroundStyle(.secondary)
                }
            }
            ProgressView(value: activity.fraction)
                .animation(reduceMotion ? nil : .linear(duration: 0.2), value: activity.fraction)
                .accessibilityLabel(activity.title)
            // La rotella mostra che il lavoro continua anche su un file lento, per esempio da scaricare da iCloud.
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini).accessibilityHidden(true)
                Text(activity.detail).lineLimit(1).truncationMode(.middle)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }
}
