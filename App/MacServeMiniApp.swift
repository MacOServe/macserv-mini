import SwiftUI

@main
struct MacServeMiniApp: App {
    @State private var server = SiteServer()

    var body: some Scene {
        Window("MacServe Mini", id: "main") {
            ContentView(server: server)
                .frame(minWidth: 460, minHeight: 360)
        }
        .windowResizability(.contentSize)
    }
}
