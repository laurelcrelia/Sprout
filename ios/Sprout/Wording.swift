import Content
import Foundation
import PlayerProgress

extension Day {
    /// "Today", or the date in words.
    var title: String {
        if self == Day(.now) { return "Today" }
        guard let date = date() else { return rawValue }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}

extension RoundRecord {
    var score: String { "\(correctCount) of \(questionCount) right" }
}
