import Charts
import FollowCore
import SwiftUI

struct FollowersChart: View {
    /// Oldest first, at least two.
    let points: [FollowerPoint]
    @State private var hoveredDate: Date?

    private var hovered: FollowerPoint? {
        guard let hoveredDate else { return nil }
        return points.min {
            abs($0.date.timeIntervalSince(hoveredDate)) < abs($1.date.timeIntervalSince(hoveredDate))
        }
    }

    /// Zoomed on the values: starting at zero would flatten every change.
    private var domain: ClosedRange<Int> {
        let counts = points.map(\.count)
        let low = counts.min() ?? 0, high = counts.max() ?? 0
        let margin = max((high - low) / 4, 2)
        return max(low - margin, 0)...(high + margin)
    }

    var body: some View {
        let shown = hovered ?? points[points.count - 1]
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Followers").font(.headline)
                Spacer()
                Text(shown.count.formatted()).font(.headline.monospacedDigit())
                Text("le \(shown.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Chart {
                ForEach(points) { point in
                    LineMark(x: .value("Date", point.date), y: .value("Followers", point.count))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    PointMark(x: .value("Date", point.date), y: .value("Followers", point.count))
                        .symbolSize(64)
                }
                if let hovered {
                    RuleMark(x: .value("Date", hovered.date))
                        .foregroundStyle(.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                }
            }
            .foregroundStyle(.blue)
            .chartYScale(domain: domain)
            .chartXScale(range: .plotDimension(padding: 12))
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
            .chartXSelection(value: $hoveredDate)
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle().fill(.clear).contentShape(.rect)
                        .onContinuousHover { phase in
                            guard case .active(let location) = phase, let frame = proxy.plotFrame else {
                                hoveredDate = nil
                                return
                            }
                            hoveredDate = proxy.value(atX: location.x - geometry[frame].minX)
                        }
                }
            }
            .frame(height: 160)
            Text("L'échelle ne part pas de zéro, pour rendre les variations visibles.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }
}
