import Content
import SwiftUI

@main
struct SproutApp: App {
    @State private var model = QuestionScreenModel(
        source: ServerQuestionSource(server: serverAddress))

    var body: some Scene {
        WindowGroup {
            QuestionScreen(model: model)
        }
    }

    /// Set in Config/Server.xcconfig.
    private static var serverAddress: URL {
        guard let text = Bundle.main.object(forInfoDictionaryKey: "SproutServer") as? String,
            let url = URL(string: text), url.host() != nil
        else { fatalError("Set SPROUT_SERVER in Config/Server.xcconfig") }
        return url
    }
}
