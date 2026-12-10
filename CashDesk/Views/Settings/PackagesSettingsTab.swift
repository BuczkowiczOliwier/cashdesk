import SwiftData
import SwiftUI

/// Packages and prices used by the client card and templates ({pakiet}, {cena}).
struct PackagesSettingsTab: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Package.sortOrder) private var queriedPackages: [Package]
    private var packages: [Package] { queriedPackages.alive }

    var body: some View {
        Form {
            Section {
                if packages.isEmpty {
                    Text("Brak pakietów. Dodaj pierwszy poniżej.")
                        .foregroundStyle(.secondary)
                }
                ForEach(packages) { package in
                    PackageRow(package: package) {
                        context.delete(package)
                        try? context.save()
                    }
                }
                .onMove(perform: move)
            } header: {
                Text("Pakiety i ceny")
            } footer: {
                Text("Wybór pakietu w karcie klienta ustawia wartość oferty. Zmiana ceny nie zmienia istniejących klientów.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Button("Dodaj pakiet", systemImage: "plus") { add() }
                Spacer()
                if packages.isEmpty {
                    Button("Przywróć domyślne") { DefaultContent.seedIfNeeded(in: context) }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func add() {
        let package = Package(name: "Nowy pakiet", price: 0, sortOrder: (packages.map(\.sortOrder).max() ?? -1) + 1)
        withAnimation(Theme.snappy) { context.insert(package) }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ordered = packages
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, package) in ordered.enumerated() { package.sortOrder = index }
    }
}

private struct PackageRow: View {
    @Bindable var package: Package
    let delete: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
                .help("Przeciągnij, aby zmienić kolejność")
            TextField("Nazwa", text: $package.name)
                .textFieldStyle(.roundedBorder)
            TextField("Cena", value: $package.price, format: .number.locale(Formatters.locale).precision(.fractionLength(0...2)))
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 110)
            Text("zł").foregroundStyle(.secondary)
            Button("Usuń pakiet", systemImage: "trash", role: .destructive, action: delete)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Usuń pakiet")
        }
    }
}
