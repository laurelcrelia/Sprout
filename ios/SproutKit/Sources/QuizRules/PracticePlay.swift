import Content

/// Practice without an end. The current question stays until the player moves on.
public struct PracticePlay: Equatable, Sendable {
    private var questions: [Question] = []
    private var seen: Set<String> = []
    private var lastID: String?
    /// Whether the current question was answered right. `nil` until it is answered.
    public private(set) var currentResult: Bool?
    public private(set) var answeredCount = 0
    public private(set) var correctCount = 0

    public init() {}

    /// `nil` when more questions are needed first.
    public var current: Question? { questions.first }

    /// True a little early, so that more questions can arrive while the player answers.
    public var needsMore: Bool { questions.count < 3 }

    /// Leaves out questions the player has already seen, unless there is nothing else.
    public mutating func add(_ more: [Question]) {
        let new = more.filter { !seen.contains($0.id) }
        questions += new
        seen.formUnion(new.map(\.id))
        guard questions.isEmpty else { return }
        questions = more
        // Not the same question twice in a row, as long as there is another one.
        if let first = questions.first, first.id == lastID { questions.append(questions.removeFirst()) }
    }

    /// Only the first answer counts.
    public mutating func answerCurrent(correctly isCorrect: Bool) {
        guard current != nil, currentResult == nil else { return }
        currentResult = isCorrect
        answeredCount += 1
        if isCorrect { correctCount += 1 }
    }

    /// Does nothing until the current question is answered.
    public mutating func moveOn() {
        guard currentResult != nil else { return }
        lastID = questions.removeFirst().id
        currentResult = nil
    }
}
