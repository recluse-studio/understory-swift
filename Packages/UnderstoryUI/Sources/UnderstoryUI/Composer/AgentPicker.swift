// Chooses the agent, model, effort and permission for a thread, all in one place.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct AgentPicker: View {
    @Binding var choice: AgentChoice
    let agents: [AgentReport]
    @State private var isOpen = false

    private var agent: AgentReport? { agents.first { $0.id == choice.agent } }
    private var model: AgentReport.Model? { agent?.models.first { $0.id == choice.model } }

    private var summary: String {
        [agent?.name ?? choice.agent.capitalized, model?.title ?? choice.model, choice.permission.title].compactMap(
            \.self
        )
        .joined(separator: " · ")
    }

    var body: some View {
        Button(summary) { isOpen = true }
            .buttonStyle(.understory(.quiet))
            .lineLimit(1)
            .accessibilityLabel("Agent: \(summary)")
            .popover(isPresented: $isOpen) {
                AgentChoiceForm(choice: $choice, agents: agents)
                    .frame(minWidth: 320, idealWidth: 380)
                    .presentationBackground(Color.poiseOverlay)
                    .presentationDetents([.medium])
            }
    }
}

struct AgentChoiceForm: View {
    @Binding var choice: AgentChoice
    let agents: [AgentReport]

    private var ready: [AgentReport] { agents.filter { $0.fix == nil || $0.id == choice.agent } }
    private var agent: AgentReport? { agents.first { $0.id == choice.agent } }
    private var efforts: [String] { agent?.models.first { $0.id == choice.model }?.efforts ?? [] }

    var body: some View {
        VStack(spacing: PoiseSpacing.gutter) {
            PoisePickerRow("Agent", selection: agentID) {
                ForEach(ready) { Text($0.name).tag($0.id) }
                if agent == nil { Text(choice.agent.capitalized).tag(choice.agent) }
            }
            PoisePickerRow("Model", selection: model) {
                Text("Agent's choice").tag(String?.none)
                ForEach(agent?.models ?? []) { Text($0.title).tag(Optional($0.id)) }
            }
            PoisePickerRow("Effort", selection: $choice.effort) {
                Text("Agent's choice").tag(String?.none)
                ForEach(efforts, id: \.self) { Text($0.capitalized).tag(Optional($0)) }
            }
            .disabled(efforts.isEmpty)
            PoisePickerRow("Permission", selection: $choice.permission) {
                ForEach(agent?.abilities.permissions ?? [choice.permission], id: \.self) { Text($0.title).tag($0) }
            }
        }
        .padding(PoiseSpacing.gutter)
    }

    /// Another agent has other models and may not offer the same permission.
    private var agentID: Binding<String> {
        Binding {
            choice.agent
        } set: { id in
            guard id != choice.agent else { return }
            let allowed = agents.first { $0.id == id }?.abilities.permissions ?? []
            choice = AgentChoice(agent: id, permission: allowed.contains(choice.permission) ? choice.permission : .ask)
        }
    }

    private var model: Binding<String?> {
        Binding {
            choice.model
        } set: { id in
            var new = choice
            new.model = id
            if let effort = new.effort, agent?.models.first(where: { $0.id == id })?.efforts.contains(effort) != true {
                new.effort = nil
            }
            choice = new
        }
    }
}
