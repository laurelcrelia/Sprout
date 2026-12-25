import Content
import Foundation

func questions(_ ids: String...) throws -> [Question] {
    try ids.map { id in
        let json = """
            {"id": "\(id)", "type": "multiple_choice", "topic": "history", "prompt": "?",
             "content": {"choices": ["A", "B"], "answerIndex": 0}, "explanation": "",
             "source": {"title": "", "url": "https://sprout.test"}}
            """
        return try JSONDecoder().decode(Question.self, from: Data(json.utf8))
    }
}
