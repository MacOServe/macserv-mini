import SwiftUI

enum SidebarItem: Hashable {
    case overview
    case systemInfo
    case sharing
    case databases
    case websites
    case service(String)
    case activity
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: SidebarItem? = .overview
    @State private var offerMove = false
    @State private var moveError: String?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Server") {
                    Label {
                        HStack {
                            Text("Overview")
                            if !model.monitor.alerts.isEmpty {
                                Spacer()
                                Text("\(model.monitor.alerts.count)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .help("Alerts")
                            }
                        }
                    } icon: {
                        Image(systemName: "server.rack")
                    }
                    .tag(SidebarItem.overview)
                }
                Section("Services") {
                    // PHP lives in Web's PHP tab.
                    ForEach(model.activeServices.filter { $0.id != "php" }) { controller in
                        ServiceSidebarRow(controller: controller).tag(SidebarItem.service(controller.id))
                    }
                }
                Section("This Mac") {
                    Label("Websites", systemImage: "globe.badge.chevron.backward").tag(SidebarItem.websites)
                    Label("Sharing", systemImage: "person.2.wave.2").tag(SidebarItem.sharing)
                    Label("Databases", systemImage: "cylinder.split.1x2").tag(SidebarItem.databases)
                }
                Section("Maintenance") {
                    Label("System Information", systemImage: "info.circle").tag(SidebarItem.systemInfo)
                    Label("Activity", systemImage: "list.bullet.rectangle").tag(SidebarItem.activity)
                    SettingsLink {
                        Label("Settings…", systemImage: "gearshape")
                    }
                    .buttonStyle(.plain)
                    HelpSidebarButton()
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            switch selection {
            case .overview, nil:
                OverviewView(selection: $selection)
            case .systemInfo:
                SystemInfoView()
            case .sharing:
                SharingView()
            case .databases:
                DatabasesView()
            case .websites:
                WebsitesView(selection: $selection)
            case .service(let id):
                if id == "php", let web = model.controller(id: "apache") {
                    // PHP is a tab of Web.
                    ServiceDetailView(controller: web, selection: $selection, initialTab: .php).id("apache-php")
                } else if let controller = model.controller(id: id) {
                    ServiceDetailView(controller: controller, selection: $selection)
                        .id(id)
                }
            case .activity:
                ActivityView()
            }
        }
    }
}

struct ServiceSidebarRow: View {
    let controller: ServiceController

    var body: some View {
        Label {
            HStack {
                Text(controller.module.displayName)
                Spacer()
                StatusDot(state: controller.state)
            }
        } icon: {
            Image(systemName: controller.module.symbolName)
        }
    }
}

/// Opens the Help window from the sidebar.
private struct HelpSidebarButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button { openWindow(id: "help") } label: {
            Label("Help", systemImage: "questionmark.circle")
        }
        .buttonStyle(.plain)
    }
}
