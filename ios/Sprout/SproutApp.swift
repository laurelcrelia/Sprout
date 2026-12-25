import Content
import Foundation
import PlayerProgress
import SwiftUI

@main
struct SproutApp: App {
    @State private var model = RoundScreenModel(
        source: ServerQuestionSource(server: serverAddress),
        progress: FileProgressStore(folder: .applicationSupportDirectory))

    var body: some Scene {
        WindowGroup {
            RoundScreen(model: model)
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
