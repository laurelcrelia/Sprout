import Content
import Foundation
import Testing

@testable import QuizRules

private func decode<T: Decodable>(_ json: String) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(json.utf8))
}

private let cairo: MapTap = try! decode(
    #"{"placeName":"Cairo","latitude":30.0444,"longitude":31.2357,"toleranceKm":300}"#)
private let order: PutInOrder = try! decode(#"{"items":["A","B","C"]}"#)

private let everest: NumberGuess = try! decode(
    #"{"unit":"metres","answer":8849,"min":0,"max":10000,"tolerance":500,"step":50}"#)

@Test func closeGuessIsRight() {
    var attempt = NumberGuessAttempt(everest)
    #expect(attempt.isCorrect == nil)
    attempt.setGuess(8500)
    attempt.confirm()
    #expect(attempt.isCorrect == true)
    #expect(attempt.difference == 349)
}

@Test func farGuessIsWrong() {
    var attempt = NumberGuessAttempt(everest)
    attempt.setGuess(2000)
    attempt.confirm()
    #expect(attempt.isCorrect == false)
    #expect(attempt.difference == 6849)
}

@Test func guessJustInsideToleranceIsRight() {
    var attempt = NumberGuessAttempt(everest)
    attempt.setGuess(8350)
    attempt.confirm()
    #expect(attempt.isCorrect == true)
}

@Test func guessSnapsToTheSliderAndStaysOnIt() {
    var attempt = NumberGuessAttempt(everest)
    #expect(attempt.guess == 5000)
    attempt.setGuess(1234)
    #expect(attempt.guess == 1250)
    attempt.setGuess(99999)
    #expect(attempt.guess == 10000)
    attempt.setGuess(-5)
    #expect(attempt.guess == 0)
}

@Test func cannotConfirmBeforeMovingTheSlider() {
    var attempt = NumberGuessAttempt(everest)
    attempt.confirm()
    #expect(!attempt.isConfirmed)
    attempt.setGuess(5010)
    #expect(!attempt.hasMoved)
    attempt.setGuess(5050)
    attempt.confirm()
    #expect(attempt.isConfirmed)
}

@Test func bigStepsReachARightAnswerAndStopAtTheEnds() {
    var attempt = NumberGuessAttempt(everest)
    attempt.move(up: true)
    #expect(attempt.guess == 5500)
    for _ in 0..<20 { attempt.move(up: true) }
    #expect(attempt.guess == 10000)
    for _ in 0..<40 { attempt.move(up: false) }
    #expect(attempt.guess == 0)
    while attempt.guess < 8349 { attempt.move(up: true) }
    attempt.confirm()
    #expect(attempt.isCorrect == true)
}

@Test func reachesBothEndsWhenTheLastNotchMissesThem() throws {
    for (max, step) in [(2345, 2), (8849, 5), (1001, 10)] {
        let question: NumberGuess = try decode(
            "{\"answer\":5,\"min\":0,\"max\":\(max),\"tolerance\":50,\"step\":\(step)}")
        var attempt = NumberGuessAttempt(question)
        attempt.setGuess(max)
        #expect(attempt.guess == max)
        attempt.setGuess(max - 1)
        #expect(attempt.guess <= max)
        attempt.setGuess(0)
        #expect(attempt.guess == 0)
    }
}

@Test func thereIsNoYearZero() throws {
    let question: NumberGuess = try decode(
        #"{"unit":"year","answer":-44,"min":-500,"max":500,"tolerance":20,"step":1}"#)
    #expect(NumberGuessAttempt(question).guess == 1)
}

@Test func cannotChangeTheGuessAfterConfirming() {
    var attempt = NumberGuessAttempt(everest)
    attempt.setGuess(2000)
    attempt.confirm()
    attempt.setGuess(8849)
    #expect(attempt.guess == 2000)
    #expect(attempt.isCorrect == false)
}

@Test func pinNearThePlaceIsRightOnceChecked() {
    var attempt = MapTapAttempt(cairo)
    #expect(attempt.isCorrect == nil)
    attempt.placePin(latitude: 30.5, longitude: 31.0)
    #expect(attempt.isCorrect == nil)
    attempt.check()
    #expect(attempt.isCorrect == true)
}

@Test func pinFarAwayIsWrong() {
    var attempt = MapTapAttempt(cairo)
    attempt.placePin(latitude: 48.8, longitude: 2.3)
    attempt.check()
    #expect(attempt.isCorrect == false)
}

@Test func cannotCheckWithoutAPin() {
    var attempt = MapTapAttempt(cairo)
    #expect(!attempt.canCheck)
    attempt.check()
    #expect(attempt.isCorrect == nil)
}

@Test func theLastPinCounts() {
    var attempt = MapTapAttempt(cairo)
    attempt.placePin(latitude: 48.8, longitude: 2.3)
    attempt.placePin(latitude: 30.0444, longitude: 31.2357)
    attempt.check()
    #expect(attempt.isCorrect == true)
}

@Test func cannotMovePinAfterChecking() {
    var attempt = MapTapAttempt(cairo)
    attempt.placePin(latitude: 48.8, longitude: 2.3)
    attempt.check()
    attempt.placePin(latitude: 30.0444, longitude: 31.2357)
    attempt.check()
    #expect(attempt.isCorrect == false)
}

@Test func rightOrderIsCorrect() {
    var attempt = PutInOrderAttempt(order, startOrder: ["C", "A", "B"])
    #expect(attempt.isCorrect == nil)
    attempt.move(from: 0, to: 2)
    attempt.check()
    #expect(attempt.order == ["A", "B", "C"])
    #expect(attempt.isCorrect == true)
}

@Test func wrongOrderIsIncorrect() {
    var attempt = PutInOrderAttempt(order, startOrder: ["C", "A", "B"])
    attempt.check()
    #expect(attempt.isCorrect == false)
}

@Test func cannotMoveAfterChecking() {
    var attempt = PutInOrderAttempt(order, startOrder: ["C", "A", "B"])
    attempt.check()
    attempt.move(from: 0, to: 2)
    #expect(attempt.order == ["C", "A", "B"])
}

@Test func ignoresMovesOutsideTheList() {
    var attempt = PutInOrderAttempt(order, startOrder: ["C", "A", "B"])
    attempt.move(from: 0, to: 5)
    #expect(attempt.order == ["C", "A", "B"])
}

@Test func neverStartsAlreadySolved() {
    #expect(PutInOrderAttempt(order, startOrder: ["A", "B", "C"]).order == ["C", "B", "A"])
    #expect(PutInOrderAttempt(order, startOrder: ["A"]).order == ["C", "B", "A"])
}
