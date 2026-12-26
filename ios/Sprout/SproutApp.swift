import Content
import Foundation
import PlayerProgress
import SwiftUI

@main
struct SproutApp: App {
    @State private var model = makeModel()

    var body: some Scene {
        WindowGroup {
            HomeScreen(model: model)
        }
    }

    private static func makeModel() -> HomeScreenModel {
        #if DEBUG
        if let model = HomeScreenModel.forAppTests() { return model }
        #endif
        return HomeScreenModel(
            source: ServerQuestionSource(server: serverAddress),
            progress: FileProgressStore(folder: .applicationSupportDirectory))
    }

    /// Set in Config/Server.xcconfig.
    private static var serverAddress: URL {
        guard let text = Bundle.main.object(forInfoDictionaryKey: "SproutServer") as? String,
            let url = URL(string: text), url.host() != nil
        else { fatalError("Set SPROUT_SERVER in Config/Server.xcconfig") }
        return url
    }
}
