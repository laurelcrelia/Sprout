import Foundation
import Testing

@testable import Content

private func decode(_ file: String) throws -> Question {
    try JSONDecoder().decode(Question.self, from: Data(contentsOf: shared(file)))
}

@Test func readsAMapQuestion() throws {
    let question = try decode("sample-map-question.json")
    guard case .mapTap(let content) = question.kind else {
        Issue.record("Expected map")
        return
    }
    #expect(content.toleranceKm == 300)
    #expect(question.answer == "Cairo")
}

@Test func readsAPutInOrderQuestion() throws {
    let question = try decode("sample-order-question.json")
    guard case .putInOrder(let content) = question.kind else {
        Issue.record("Expected put in order")
        return
    }
    #expect(content.items.count == 4)
    #expect(question.answer.hasPrefix("Great Pyramid built → "))
}

@Test func rejectsAPlaceOffTheEarth() {
    let json = """
        {"id":"x","type":"map_tap","topic":"t","prompt":"?","explanation":"",
         "content":{"placeName":"P","latitude":95,"longitude":0,"toleranceKm":10},
         "source":{"title":"","url":"https://sprout.test"}}
        """
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(Question.self, from: Data(json.utf8))
    }
}

@Test func rejectsDuplicateOrderItems() {
    let json = """
        {"id":"x","type":"put_in_order","topic":"t","prompt":"?","explanation":"",
         "content":{"items":["A","A"]},
         "source":{"title":"","url":"https://sprout.test"}}
        """
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(Question.self, from: Data(json.utf8))
    }
}

@Test func distanceBetweenParisAndLondonIsAbout344Km() {
    let paris = MapTap(placeName: "Paris", latitude: 48.8566, longitude: 2.3522, toleranceKm: 1)
    let km = paris.distanceKm(latitude: 51.5074, longitude: -0.1278)
    #expect(abs(km - 344) < 5)
}

@Test func readsANumberQuestion() throws {
    let question = try decode("sample-number-question.json")
    guard case .numberGuess(let content) = question.kind else {
        Issue.record("Expected number guess")
        return
    }
    #expect(content.tolerance == 500)
    #expect(question.answer == "8,849 metres")
    #expect(question.isRightWhenClose)
    #expect(content.formatWithoutUnit(10000) == "10,000")
    #expect(content.formatGap(1) == "1")
    #expect(content.formatGap(349) == "349 metres")
}

@Test func showsYearsAndGaps() throws {
    let json = """
        {"id":"x","type":"number_guess","topic":"t","prompt":"?","explanation":"",
         "content":{"unit":"year","answer":-44,"min":-100,"max":100,"tolerance":5,"step":1},
         "source":{"title":"","url":"https://sprout.test"}}
        """
    let question = try JSONDecoder().decode(Question.self, from: Data(json.utf8))
    #expect(question.answer == "44 BC")
    guard case .numberGuess(let content) = question.kind else { return }
    #expect(content.formatGap(1) == "1 year")
    #expect(content.formatGap(30) == "30 years")
}

@Test func rejectsAnAnswerOffTheSlider() {
    let json = """
        {"id":"x","type":"number_guess","topic":"t","prompt":"?","explanation":"",
         "content":{"answer":500,"min":0,"max":100,"tolerance":5,"step":1},
         "source":{"title":"","url":"https://sprout.test"}}
        """
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(Question.self, from: Data(json.utf8))
    }
}

@Test func skipsANewTypeAnOlderAppCannotRead() throws {
    let round = """
        {"questions":[
          {"id":"a","type":"hologram","topic":"t","prompt":"?","explanation":"","content":{},
           "source":{"title":"","url":"https://sprout.test"}},
          {"id":"b","type":"put_in_order","topic":"t","prompt":"?","explanation":"",
           "content":{"items":["A","B"]},"source":{"title":"","url":"https://sprout.test"}}]}
        """
    struct Wrapper: Decodable {
        let questions: [Question]
        init(from decoder: any Decoder) throws {
            questions = try decoder.container(keyedBy: Keys.self)
                .decodeReadableQuestions(forKey: .questions)
        }
        enum Keys: CodingKey { case questions }
    }
    let read = try JSONDecoder().decode(Wrapper.self, from: Data(round.utf8))
    #expect(read.questions.map(\.id) == ["b"])
}

@Test func tellsTheServerEveryTypeItCanRead() {
    #expect(Set(Question.knownTypes) == ["multiple_choice", "map_tap", "put_in_order", "number_guess"])
}
