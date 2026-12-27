import Content

/// Practice without an end, until the questions run out. The current question stays until the player moves on.
/// A question the player has had never comes again, unless they start over with a new `PracticePlay`.
public struct PracticePlay: Equatable, Sendable {
    private var questions: [Question] = []
    /// Questions the player has had, so that they never come again.
    private var had: Set<String> = []
    /// Whether the current question was answered right. `nil` until it is answered.
    public private(set) var currentResult: Bool?
    public private(set) var answeredCount = 0
    public private(set) var correctCount = 0

    public init() {}

    /// `nil` when more questions are needed first.
    public var current: Question? { questions.first }

    /// True a little early, so that more questions can arrive while the player answers.
    public var needsMore: Bool { questions.count < 3 }

    /// What to ask the server to leave out: the questions had, and the ones already waiting.
    public var excludedIDs: Set<String> { had.union(questions.map(\.id)) }

    /// Leaves out questions already had or waiting. Returns how many were new.
    @discardableResult
    public mutating func add(_ more: [Question]) -> Int {
        var known = excludedIDs
        let new = more.filter { known.insert($0.id).inserted }
        questions += new
        return new.count
    }

    /// Starts on a new choice of topics or level. What the player has had stays had, and so does the score.
    public mutating func changeChoice() {
        if current != nil { had.insert(questions[0].id) }
        questions = []
        currentResult = nil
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
        had.insert(questions.removeFirst().id)
        currentResult = nil
    }
}
