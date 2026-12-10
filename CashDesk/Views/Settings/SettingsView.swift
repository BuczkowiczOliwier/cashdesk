import SwiftUI

/// ⌘, – app settings.
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("Ogólne", systemImage: "gearshape") }
            CallSettingsTab()
                .tabItem { Label("Dzwonienie", systemImage: "phone") }
            PackagesSettingsTab()
                .tabItem { Label("Pakiety", systemImage: "shippingbox") }
            DataSettingsTab()
                .tabItem { Label("Dane", systemImage: "externaldrive") }
        }
        .frame(width: 580)
        .frame(minHeight: 440)
    }
}

#Preview {
    SettingsView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
}
