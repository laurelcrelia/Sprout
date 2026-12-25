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

@Test func tapNearThePlaceIsRight() {
    var attempt = MapTapAttempt(cairo)
    #expect(attempt.isCorrect == nil)
    attempt.tap(latitude: 30.5, longitude: 31.0)
    #expect(attempt.isCorrect == true)
}

@Test func tapFarAwayIsWrong() {
    var attempt = MapTapAttempt(cairo)
    attempt.tap(latitude: 48.8, longitude: 2.3)
    #expect(attempt.isCorrect == false)
}

@Test func onlyTheFirstTapCounts() {
    var attempt = MapTapAttempt(cairo)
    attempt.tap(latitude: 48.8, longitude: 2.3)
    attempt.tap(latitude: 30.0444, longitude: 31.2357)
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
