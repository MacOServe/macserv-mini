import SwiftUI

struct ContentView: View {
    @Bindable var server: SiteServer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Folder").font(.headline)
                    Text(server.folder?.path ?? "None chosen")
                        .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                Button("Choose…") { server.chooseFolder() }
            }
            HStack {
                Stepper("Port \(server.port)", value: $server.port, in: 1024...65535)
                    .disabled(server.isRunning)
                Spacer()
                if server.isRunning, let url = server.address {
                    Link("Open \(url.absoluteString)", destination: url)
                }
                Button(server.isRunning ? "Stop" : "Start") {
                    server.isRunning ? server.stop() : server.start()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(server.folder == nil)
            }
            Toggle("Open at login (and start serving)", isOn: Binding(
                get: { server.loginItemEnabled }, set: { server.setLoginItem($0) }))
            ScrollView {
                Text(server.log.isEmpty ? "Caddy's log appears here." : server.log)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(8)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(20)
    }
}
