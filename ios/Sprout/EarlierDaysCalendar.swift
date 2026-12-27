import Content
import PlayerProgress
import SwiftUI

/// Today and earlier days as a month calendar, with buttons to go back to earlier months.
struct EarlierDaysCalendar: View {
    let overview: RoundOverview
    let today: Day
    /// Opens a day's round. Not links, because a list opens every link in a row at once.
    let onOpen: (Day) -> Void

    /// 0 is the newest month.
    @State private var monthIndex = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        let months = RoundCalendar.months(for: overview, today: today)
        if months.indices.contains(monthIndex) {
            let month = months[monthIndex]
            VStack(spacing: 12) {
                header(month: month, count: months.count)
                if typeSize.isAccessibilitySize {
                    list(month)
                } else {
                    grid(month)
                    legend
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func header(month: RoundCalendar, count: Int) -> some View {
        HStack {
            Button {
                monthIndex += 1
            } label: {
                Label("Earlier month", systemImage: "chevron.left")
                    .labelStyle(.iconOnly)
            }
            .disabled(monthIndex >= count - 1)
            Spacer()
            Text(title(month))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                monthIndex -= 1
            } label: {
                Label("Later month", systemImage: "chevron.right")
                    .labelStyle(.iconOnly)
            }
            .disabled(monthIndex <= 0)
        }
        .buttonStyle(.borderless)
    }

    private func grid(_ month: RoundCalendar) -> some View {
        VStack(spacing: 4) {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(Calendar.current.veryShortWeekdaySymbols.enumerated()), id: \.offset) {
                    _, symbol in
                    Text(symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            ForEach(Array(month.weeks.enumerated()), id: \.offset) { _, week in
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(0..<7, id: \.self) { place in
                        if let cell = week[place] {
                            DayCell(cell: cell, onOpen: onOpen)
                        } else {
                            Color.clear.frame(height: 44)
                        }
                    }
                }
            }
        }
    }

    /// Big text doesn't fit seven columns, so list the days that have a round instead.
    private func list(_ month: RoundCalendar) -> some View {
        let cells = month.weeks.flatMap { $0 }.compactMap { $0 }.filter(\.hasRound).reversed()
        return VStack(alignment: .leading, spacing: 8) {
            if cells.isEmpty {
                Text("No rounds this month.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(cells)) { cell in
                Button {
                    onOpen(cell.day)
                } label: {
                    Label {
                        Text(
                            "\(cell.isToday ? "Today, " : "")\(cell.number): \(cell.status.map(describe) ?? "")\(scoreText(cell.score).map { ", \($0)" } ?? "")"
                        )
                    } icon: {
                        Image(systemName: cell.status.map(symbol) ?? "circle")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var legend: some View {
        let statuses: [RoundCalendar.Status] = [.finished, .started, .notPlayed]
        let items = ForEach(statuses, id: \.self) { status in
            Label(describe(status), systemImage: symbol(status))
                .labelStyle(.titleAndIcon)
                .lineLimit(1)
                .fixedSize()
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { items }
            VStack(alignment: .leading, spacing: 4) { items }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private func title(_ month: RoundCalendar) -> String {
        month.firstDay.date()?.formatted(.dateTime.month(.wide).year()) ?? ""
    }
}

private func describe(_ status: RoundCalendar.Status) -> String {
    switch status {
    case .finished: "Finished"
    case .started: "Started"
    case .notPlayed: "Not played yet"
    case .noRound: "No round"
    }
}

private func scoreText(_ score: RoundCalendar.Score?) -> String? {
    score.map { "\($0.correct)/\($0.total)" }
}

private func symbol(_ status: RoundCalendar.Status) -> String {
    switch status {
    case .finished: "checkmark.circle.fill"
    case .started: "circle.lefthalf.filled"
    case .notPlayed: "circle"
    case .noRound: "minus"
    }
}

private struct DayCell: View {
    let cell: RoundCalendar.Cell
    let onOpen: (Day) -> Void

    var body: some View {
        if cell.hasRound {
            Button { onOpen(cell.day) } label: { content }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .accessibilityAddTraits(.isButton)
        } else {
            content
                .opacity(0.4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
        }
    }

    private var content: some View {
        VStack(spacing: 2) {
            Text("\(cell.number)")
                .font(.callout)
            if let score = scoreText(cell.score) {
                Text(score)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else if let status = cell.status, cell.hasRound {
                Image(systemName: symbol(status))
                    .font(.caption2)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(.quaternary.opacity(cell.hasRound ? 0.6 : 0.2), in: .rect(cornerRadius: 8))
        .overlay {
            if cell.isToday {
                RoundedRectangle(cornerRadius: 8).strokeBorder(.primary, lineWidth: 2)
            }
        }
    }

    private var label: String {
        let date = cell.day.date()?.formatted(.dateTime.day().month(.wide)) ?? "\(cell.number)"
        let day = cell.isToday ? "Today, \(date)" : date
        guard let status = cell.status else { return day }
        let score = scoreText(cell.score).map { ", \($0)" } ?? ""
        return "\(day), \(describe(status))\(score)"
    }
}
