import NotchOutCore
import SwiftUI

struct StatsView: View {
    let stats: StatsRecorder
    @Environment(\.strings) private var t

    var body: some View {
        // Reading `today` keeps the table current while the window is open.
        let _ = stats.today
        Form {
            Section {
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 8) {
                    GridRow {
                        Text(t("Day")).gridColumnAlignment(.leading)
                        ForEach([t("Taken"), t("Snoozed"), t("Skipped"), t("Ignored"), t("Active")], id: \.self) { Text($0) }
                    }
                    .foregroundStyle(.secondary)
                    Divider()
                    ForEach(stats.recentWeek(), id: \.date) { date, day in
                        GridRow {
                            Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(t.number(day.completed))
                            Text(t.number(day.snoozed))
                            Text(t.number(day.skipped))
                            Text(t.number(day.ignored))
                            Text(time(day.activeSeconds))
                        }
                        .monospacedDigit()
                    }
                }
            } footer: {
                Text(t("Only stored on this Mac.")).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func time(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        let left = t("{minutes}m", ["minutes": t.number(minutes % 60)])
        return minutes < 60 ? left : t("{hours}h", ["hours": t.number(minutes / 60)]) + " " + left
    }
}
