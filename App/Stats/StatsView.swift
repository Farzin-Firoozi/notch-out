import NotchOutCore
import SwiftUI

struct StatsView: View {
    let stats: StatsRecorder

    var body: some View {
        // Reading `today` keeps the table current while the window is open.
        let _ = stats.today
        Form {
            Section {
                Grid(alignment: .trailing, horizontalSpacing: 16, verticalSpacing: 8) {
                    GridRow {
                        Text("Day").gridColumnAlignment(.leading)
                        ForEach(["Taken", "Snoozed", "Skipped", "Ignored", "Active"], id: \.self) { Text($0) }
                    }
                    .foregroundStyle(.secondary)
                    Divider()
                    ForEach(stats.recentWeek(), id: \.date) { date, day in
                        GridRow {
                            Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(day.completed)")
                            Text("\(day.snoozed)")
                            Text("\(day.skipped)")
                            Text("\(day.ignored)")
                            Text(Self.time(day.activeSeconds))
                        }
                        .monospacedDigit()
                    }
                }
            } footer: {
                Text("Only stored on this Mac.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    static func time(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }
}
