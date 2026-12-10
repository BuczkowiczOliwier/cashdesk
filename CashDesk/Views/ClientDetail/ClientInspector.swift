import SwiftData
import SwiftUI

/// Client card shown in the inspector column.
struct ClientInspector: View {
    @Bindable var client: Client

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                InspectorHeader(client: client)
                QuickActionsBar(client: client)
                StageSelector(client: client)
                EngagementSection(client: client)
                NextStepSection(client: client)
                HistorySection(client: client)
                AttachmentsSection(client: client)
                DetailsSection(client: client)
                PaymentsSection(client: client)
            }
            .padding(Theme.Spacing.m)
        }
        .background(Theme.windowBackground)
    }
}

#Preview {
    ClientInspector(client: PreviewData.sampleClient)
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 400, height: 1100)
}
