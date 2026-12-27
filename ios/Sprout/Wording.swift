import Content
import Foundation
import PlayerProgress
import SwiftUI

/// The two ways to play, each with its own icon, colour and words.
enum Mode {
    static let dailyIcon = "calendar"
    static let practiceIcon = "infinity"
    static let dailyColor = Color("SproutGreen")
    static let practiceColor = Color.indigo

    static let practiceNote = "Practice never ends and doesn't change your daily result."
}

extension PracticeLevel {
    var name: String {
        switch self {
        case .mix: "A mix of all"
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }
}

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

    var isPerfect: Bool { questionCount > 0 && correctCount == questionCount }

    /// Friendly, and never makes a low score feel bad.
    var message: String {
        if isPerfect { return "Perfect round!" }
        guard questionCount > 0 else { return "Well played!" }
        switch Double(correctCount) / Double(questionCount) {
        case ..<0.4: return "Every round teaches you something new."
        case ..<0.8: return "Nice work, you're growing!"
        default: return "So close to perfect, great job!"
        }
    }
}
