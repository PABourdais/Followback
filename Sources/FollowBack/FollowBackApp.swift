import SwiftUI

@main
struct FollowBackApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("FollowBack", id: "main") {
            ContentView(model: model)
                .frame(minWidth: 640, minHeight: 440)
        }
        .defaultSize(width: 820, height: 640)
    }
}
