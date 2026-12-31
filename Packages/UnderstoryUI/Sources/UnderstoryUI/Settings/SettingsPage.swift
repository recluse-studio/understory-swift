// Shows the nine settings, and names the computer they change.
import PoiseKit
import SwiftUI
import UnderstoryKit

public struct SettingsPage: View {
    let model: HostModel
    @State private var chosen: UUID?
    @State private var sheet: Sheet?
    @State private var firstRun: PoiseFirstRunPresentation?
    @AppStorage(NeedsYouNotice.settingKey) private var notifies = true

    private enum Sheet: String, Identifiable {
        case pair, devices, about, connect
        var id: String { rawValue }
    }

    public init(model: HostModel) { self.model = model }

    private var computer: ComputerModel? { model.computer(chosen) ?? model.computers.first }

    public var body: some View {
        Group {
            if let computer, computer.isConnected {
                page(computer)
            } else if let computer {
                OfflineState(computer: computer)
            } else {
                PoiseEmptyState(EmptyState.noComputer) { sheet = .connect }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.poiseGround)
        .preferredColorScheme(.dark)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .pair: if let computer { PairDeviceSheet(computer: computer) }
            case .devices: if let computer { PairedDeviceList(computer: computer) }
            case .about: AboutView()
            case .connect: ConnectComputerView(model: model)
            }
        }
        .poiseFirstRun(FirstRunContent.content, presentation: $firstRun, showOnLaunch: false)
    }

    private func page(_ computer: ComputerModel) -> some View {
        PoiseSettingsPage(
            subtitle: "These change \(computer.name).", onResetDefaults: { reset(computer) },
            onHowItWorks: { firstRun = .reopened }
        ) {
            if model.computers.count > 1 {
                ActionMenu(
                    computer.name,
                    items: model.computers.map { other in
                        PoiseMenuItem(id: other.id.uuidString, title: other.name) { chosen = other.id }
                    })
            }
            newThreads(computer)
            devices(computer)
            attention(computer)
            Button("About Understory") { sheet = .about }.buttonStyle(.understory(.quiet))
        }
    }

    private func newThreads(_ computer: ComputerModel) -> some View {
        let agent = computer.agents.first { $0.id == computer.settings.newThread.agent }
        return PoiseSettingsSection("New threads") {
            PoisePickerRow(SettingsContent.NewThreads.agent, selection: setting(\.newThread.agent, computer)) {
                ForEach(computer.agents) { Text($0.name).tag($0.id) }
                if agent == nil {
                    Text(computer.settings.newThread.agent.capitalized).tag(computer.settings.newThread.agent)
                }
            }
            PoisePickerRow(SettingsContent.NewThreads.permission, selection: setting(\.newThread.permission, computer))
            {
                ForEach(agent?.abilities.permissions ?? [computer.settings.newThread.permission], id: \.self) {
                    Text($0.title).tag($0)
                }
            }
            PoisePickerRow(SettingsContent.NewThreads.place, selection: setting(\.usesWorktree, computer)) {
                Text("Its own copy").tag(true)
                Text("The project folder").tag(false)
            }
        }
    }

    private func devices(_ computer: ComputerModel) -> some View {
        PoiseSettingsSection("Devices") {
            PoiseToggleRow(
                SettingsContent.Devices.allow, hint: SettingsContent.Devices.allowHint,
                isOn: setting(\.allowsOtherDevices, computer))
            PoiseActionRow(SettingsContent.Devices.pair, buttonTitle: "Show Code") { sheet = .pair }
                .disabled(!computer.settings.allowsOtherDevices)
            PoiseActionRow(SettingsContent.Devices.paired, buttonTitle: "Show Devices") { sheet = .devices }
        }
    }

    /// A phone holds no connection in the background, so its limit is said plainly.
    private static let noticeHint =
        ThisDevice.isTouch
        ? "On this \(ThisDevice.name), notices arrive only while Understory is open and connected."
        : "This one belongs to this Mac."

    private func attention(_ computer: ComputerModel) -> some View {
        PoiseSettingsSection("Attention") {
            PoiseToggleRow(
                SettingsContent.Attention.notify, hint: Self.noticeHint, isOn: $notifies)
            PoisePickerRow(SettingsContent.Attention.settle, selection: setting(\.settleAfterHours, computer)) {
                ForEach(SettingsContent.settleChoices, id: \.title) { Text($0.title).tag($0.hours) }
            }
            PoiseToggleRow(SettingsContent.Attention.awake, isOn: setting(\.keepsAwake, computer))
        }
    }

    /// Changes one setting on the computer, starting from what it holds now.
    private func setting<Value: Equatable>(_ path: WritableKeyPath<HostSettings, Value>, _ computer: ComputerModel)
        -> Binding<Value>
    {
        Binding {
            computer.settings[keyPath: path]
        } set: { value in
            var settings = computer.settings
            settings[keyPath: path] = value
            Task { await computer.save(settings) }
        }
    }

    private func reset(_ computer: ComputerModel) {
        notifies = true
        Task { await computer.save(HostSettings()) }
    }
}
