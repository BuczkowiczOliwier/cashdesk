import SwiftData
import SwiftUI

/// Context menu shared by the table, the kanban cards and the dashboard.
struct ClientActionsMenu: View {
    let client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    var body: some View {
        Button("Otwórz kartę klienta", systemImage: "person.crop.rectangle") {
            appState.openClient(client.id)
        }
        Divider()
        Button("Zadzwoń", systemImage: "phone") {
            SystemActions.call(client.phone)
        }
        .disabled(client.phone.trimmed.isEmpty)
        Button("Napisz e-mail", systemImage: "envelope") {
            SystemActions.email(client.email)
        }
        .disabled(client.email.trimmed.isEmpty)
        Button("Wiadomość z szablonu…", systemImage: "text.bubble") {
            appState.templateMessageRequest = ClientRef(id: client.id)
        }
        Divider()
        Picker("Zmień etap", selection: stageBinding) {
            ForEach(PipelineStage.allCases) { stage in
                Text(stage.title).tag(stage)
            }
        }
        .pickerStyle(.menu)
        Divider()
        if client.engagement != .realization {
            Button("Przenieś do Realizacji", systemImage: ClientEngagement.realization.symbol) {
                move(to: .realization)
            }
        }
        if client.engagement != .care {
            Button("Przenieś do Opieki…", systemImage: ClientEngagement.care.symbol) {
                move(to: .care)
            }
        }
        if client.engagement != .prospect {
            Button("Cofnij do potencjalnych", systemImage: "arrow.uturn.backward") {
                move(to: .prospect)
            }
        }
        Divider()
        Button("Usuń…", systemImage: "trash", role: .destructive) {
            appState.requestDelete(client)
        }
    }

    private func move(to engagement: ClientEngagement) {
        withAnimation(Theme.snappy) {
            appState.requestMove(client, to: engagement, context: context)
        }
    }

    /// Writes go through `AppState` so „Przegrany” asks for a reason and a win is celebrated.
    private var stageBinding: Binding<PipelineStage> {
        Binding(
            get: { client.stage },
            set: { stage in
                withAnimation(Theme.snappy) {
                    appState.requestStageChange(client, to: stage, context: context)
                }
            }
        )
    }
}
