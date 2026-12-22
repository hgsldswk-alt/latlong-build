import Charts
import SwiftUI

struct StatisticsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.fieldAccent) private var accent

    var body: some View {
        let rows = model.library.rows(for: model.viewedProjectID)
        let counts = Dictionary(grouping: rows) { Calendar.current.startOfDay(for: $0.savedTime) }
            .mapValues(\.count)
        let dates = Array(counts.keys.sorted().suffix(14))
        Page {
            VStack(alignment: .leading, spacing: 8) {
                Text(model.libraryProjectName).font(.headline)
                Text(L.f("points.count", rows.count))
                    .font(.system(.largeTitle, design: .rounded).bold())
                LabeledContent(L.t("source.device"), value: rows.filter { $0.source == .device }.count.formatted())
                LabeledContent(L.t("source.imported"), value: rows.filter { $0.source == .imported }.count.formatted())
                LabeledContent(L.t("quality.low"), value: rows.filter { $0.quality == .low }.count.formatted())
            }
            .panel()
            if rows.isEmpty {
                Text(L.t("points.empty")).foregroundStyle(D.muted).panel()
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("statistics.daily")).font(.headline)
                    Chart(dates, id: \.self) { day in
                        BarMark(
                            x: .value(L.t("statistics.date"), day, unit: .day),
                            y: .value(L.t("statistics.count"), counts[day, default: 0])
                        )
                        .foregroundStyle(accent)
                    }
                    .frame(height: 190)
                    .accessibilityIdentifier("statistics.chart")
                }
                .panel()
            }
        }
        .navigationTitle(L.t("premium.statistics")).navigationBarTitleDisplayMode(.inline)
    }
}
