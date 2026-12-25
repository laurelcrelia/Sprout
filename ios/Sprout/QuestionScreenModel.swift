import Content
import Observation

@MainActor @Observable
final class QuestionScreenModel {
    enum State {
        case loading
        case loaded(Question)
        case failed
    }

    private(set) var state = State.loading
    private let source: any QuestionSource

    init(source: any QuestionSource) {
        self.source = source
    }

    func load() async {
        state = .loading
        do {
            state = .loaded(try await source.latestQuestion())
        } catch {
            state = .failed
        }
    }
}
